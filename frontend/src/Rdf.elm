module Rdf exposing (Graf, Kant, Ledd, Sidelenke, Utsagn, begrep, kort, lokalnavn, xsd, objekter, alleVia, arvedeEgenskaper, beskrivelse, diagramFor, direkteEgenskaper, emneBarn, emneRot, fraUtsagn, navn, overklasser, underklasser, utenEmne, verdityper)

import Dict exposing (Dict)
import Set exposing (Set)


type alias Ledd =
    { slag : String
    , verdi : String
    , språk : Maybe String
    , datatype : Maybe String
    }


type alias Utsagn =
    { subjekt : Ledd
    , predikat : Ledd
    , objekt : Ledd
    }


type alias Sidelenke =
    { iri : String
    , sti : String
    , erEmne : Bool
    }


type alias Kant =
    { fra : String, til : String, navn : String }


type alias Graf =
    { utsagn : List Utsagn
    , sider : Dict String Sidelenke
    , perSubjekt : Dict String (List Utsagn)
    , pekerTil : Dict ( String, String ) (List String)
    }


fraUtsagn : List Sidelenke -> List Utsagn -> Graf
fraUtsagn sider utsagn =
    let
        registrer rad ( perSubjekt, pekerTil ) =
            if rad.subjekt.slag /= "NamedNode" then
                ( perSubjekt, pekerTil )

            else
                ( Dict.update rad.subjekt.verdi (Maybe.withDefault [] >> (::) rad >> Just) perSubjekt
                , if rad.objekt.slag == "NamedNode" then
                    Dict.update ( rad.predikat.verdi, rad.objekt.verdi )
                        (Maybe.withDefault [] >> (::) rad.subjekt.verdi >> Just) pekerTil

                  else
                    pekerTil
                )

        ( subjekter, lenker ) =
            List.foldr registrer ( Dict.empty, Dict.empty ) utsagn
    in
    { utsagn = utsagn
    , sider = Dict.fromList (List.map (\side -> ( side.iri, side )) sider)
    , perSubjekt = subjekter
    , pekerTil = lenker
    }


rdfs : String
rdfs =
    "http://www.w3.org/2000/01/rdf-schema#"


skos : String
skos =
    "http://www.w3.org/2004/02/skos/core#"


emneEgenskap : String
emneEgenskap =
    "http://purl.org/dc/terms/subject"


erEmne : Graf -> String -> Bool
erEmne graf iri =
    Dict.get iri graf.sider |> Maybe.map .erEmne |> Maybe.withDefault False


foretrukketTekst : Graf -> String -> List String -> Maybe String
foretrukketTekst graf iri egenskaper =
    let
        språkvalg ledd =
            case String.split "-" (String.toLower (Maybe.withDefault "" ledd.språk)) of
                "nb" :: _ -> 0
                "no" :: _ -> 1
                "nn" :: _ -> 1
                "" :: _ -> 2
                _ -> 3

        prioriter { predikat, objekt } =
            if objekt.slag == "Literal" && not (String.isEmpty (String.trim objekt.verdi)) then
                egenskaper
                    |> List.indexedMap Tuple.pair
                    |> List.filter (\( _, egenskap ) -> egenskap == predikat.verdi)
                    |> List.head
                    |> Maybe.map (\( rang, _ ) -> ( ( språkvalg objekt, rang ), objekt.verdi ))

            else
                Nothing
    in
    Dict.get iri graf.perSubjekt
        |> Maybe.withDefault []
        |> List.filterMap prioriter
        |> List.sortBy Tuple.first
        |> List.head
        |> Maybe.map Tuple.second


navn : Graf -> String -> String
navn graf iri =
    let
        etiketter =
            if erEmne graf iri then
                [ skos ++ "prefLabel", rdfs ++ "label" ]

            else
                [ rdfs ++ "label", skos ++ "prefLabel" ]
    in
    foretrukketTekst graf iri etiketter |> Maybe.withDefault (lokalnavn iri)


beskrivelse : Graf -> String -> String
beskrivelse graf iri =
    let
        egenskaper =
            if erEmne graf iri then
                [ skos ++ "definition", rdfs ++ "comment" ]

            else
                [ rdfs ++ "comment", skos ++ "definition" ]
    in
    foretrukketTekst graf iri egenskaper |> Maybe.withDefault ""


innkommende : Graf -> String -> String -> List String
innkommende graf egenskap iri =
    Dict.get ( egenskap, iri ) graf.pekerTil |> Maybe.withDefault []


objekter : Graf -> String -> String -> List String
objekter graf egenskap iri =
    Dict.get iri graf.perSubjekt
        |> Maybe.withDefault []
        |> List.filterMap
            (\{ predikat, objekt } ->
                if predikat.verdi == egenskap && objekt.slag == "NamedNode" then
                    Just objekt.verdi

                else
                    Nothing
            )


underemner : Graf -> String -> List String
underemner graf iri =
    innkommende graf (skos ++ "broader") iri ++ objekter graf (skos ++ "narrower") iri
        |> List.filter (erEmne graf)


emneRot : Graf -> List String
emneRot graf =
    let
        emner =
            Dict.values graf.sider |> List.filter .erEmne |> List.map .iri

        erRot iri =
            not (List.isEmpty (innkommende graf (skos ++ "hasTopConcept") iri))
                || not (List.isEmpty (objekter graf (skos ++ "topConceptOf") iri))
                || not (List.any (erEmne graf)
                    (objekter graf (skos ++ "broader") iri ++ innkommende graf (skos ++ "narrower") iri))

        røtter =
            List.filter erRot emner

        -- En syklus uten en oppgitt rot trenger én inngang fra menyen.
        leggTil iri ( sett, ekstra ) =
            if Set.member iri sett then
                ( sett, ekstra )

            else
                ( besøk (underemner graf) [ iri ] sett, iri :: ekstra )

        ( _, flere ) =
            List.foldl leggTil ( besøk (underemner graf) røtter Set.empty, [] ) emner
    in
    røtter ++ List.reverse flere


utenEmne : Graf -> List Sidelenke -> List String
utenEmne graf sider =
    sider
        |> List.filter (\side -> not side.erEmne && not (List.any (erEmne graf) (objekter graf emneEgenskap side.iri)))
        |> List.map .iri


emneBarn : Graf -> String -> List String
emneBarn graf iri =
    underemner graf iri ++ innkommende graf emneEgenskap iri
        |> List.filter (\id -> Dict.member id graf.sider)
        |> Set.fromList
        |> Set.toList


overklasser : Graf -> String -> List String
overklasser graf =
    objekter graf (rdfs ++ "subClassOf")


underklasser : Graf -> String -> List String
underklasser graf =
    innkommende graf (rdfs ++ "subClassOf")


alleVia : (String -> List String) -> String -> Set String
alleVia naboer start =
    besøk naboer [ start ] Set.empty


besøk : (String -> List String) -> List String -> Set String -> Set String
besøk naboer kø sett =
    case kø of
        [] ->
            sett

        iri :: resten ->
            if Set.member iri sett then
                besøk naboer resten sett

            else
                besøk naboer (naboer iri ++ resten) (Set.insert iri sett)


direkteEgenskaper : Graf -> String -> List String
direkteEgenskaper graf =
    innkommende graf (rdfs ++ "domain")


verdityper : Graf -> String -> List String
verdityper graf =
    objekter graf (rdfs ++ "range")


arvedeEgenskaper : Graf -> String -> List String
arvedeEgenskaper graf iri =
    alleVia (overklasser graf) iri
        |> Set.remove iri
        |> Set.toList
        |> List.concatMap (direkteEgenskaper graf)
        |> Set.fromList
        |> Set.toList
        |> List.filter (\id -> not (List.member id (direkteEgenskaper graf iri)))


diagramFor : Graf -> String -> { noder : List { id : String, navn : String, sti : String }, kanter : List Kant }
diagramFor graf tema =
    let
        klassesider =
            Dict.values graf.sider |> List.filter (not << .erEmne)

        klasser =
            if String.isEmpty tema then
                Set.fromList (List.map .iri klassesider)

            else
                alleVia (underemner graf) tema
                    |> Set.toList
                    |> List.concatMap (innkommende graf emneEgenskap)
                    |> Set.fromList

        relasjoner =
            klassesider
                |> List.concatMap (\fra ->
                    direkteEgenskaper graf fra.iri
                        |> List.concatMap (\egenskap ->
                            verdityper graf egenskap
                                |> List.map (\til -> { fra = fra.iri, til = til, navn = navn graf egenskap })
                        )
                   )

        arv =
            klassesider
                |> List.concatMap
                    (\side ->
                        List.map (\forelder -> { fra = side.iri, til = forelder, navn = "er en type" })
                            (overklasser graf side.iri)
                    )

        kandidater =
            arv ++ relasjoner

        nabokanter =
            List.filter (\kant -> Set.member kant.fra klasser || Set.member kant.til klasser) kandidater

        noder =
            Set.union klasser (Set.fromList (List.concatMap (\kant -> [ kant.fra, kant.til ]) nabokanter))
                |> Set.toList
                |> List.filterMap
                    (\id ->
                        Dict.get id graf.sider
                            |> Maybe.andThen
                                (\side ->
                                    if side.erEmne then
                                        Nothing

                                    else
                                        Just { id = id, navn = navn graf id, sti = side.sti }
                                )
                    )

        synlige =
            Set.fromList (List.map .id noder)
    in
    { noder = noder
    , kanter = List.filter (\kant -> Set.member kant.fra synlige && Set.member kant.til synlige) kandidater
    }


begrep : String
begrep =
    "https://ontologi.no/begrep/"


xsd : String
xsd =
    "http://www.w3.org/2001/XMLSchema#"


kort : String -> String
kort iri =
    if String.startsWith begrep iri then
        String.dropLeft (String.length begrep) iri

    else
        iri


lokalnavn : String -> String
lokalnavn iri =
    String.replace "#" "/" iri
        |> String.replace ":" "/"
        |> String.split "/"
        |> List.reverse
        |> List.head
        |> Maybe.andThen (\navnedel -> if String.isEmpty navnedel then Nothing else Just navnedel)
        |> Maybe.withDefault iri
