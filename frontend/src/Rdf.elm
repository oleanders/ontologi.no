module Rdf exposing (Graf, Kant, Ledd, Sidelenke, Utsagn, begrep, kort, xsd, objekter, alleVia, lesNorsk, arvedeEgenskaper, beskrivelse, diagramFor, heltDiagram, direkteEgenskaper, emneBarn, emneRot, fraUtsagn, navn, overklasser, underklasser, utenEmne, verdityper)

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
    { fra : String, til : String, navn : String, arv : Bool }


type alias Graf =
    { utsagn : List Utsagn
    , sider : Dict String Sidelenke
    }


fraUtsagn : List Sidelenke -> List Utsagn -> Graf
fraUtsagn sider utsagn =
    { utsagn = utsagn, sider = Dict.fromList (List.map (\side -> ( side.iri, side )) sider) }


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


lesNorsk : Graf -> String -> String -> Maybe String
lesNorsk graf iri egenskap =
    graf.utsagn
        |> List.filterMap
            (\{ subjekt, predikat, objekt } ->
                if subjekt.slag == "NamedNode" && subjekt.verdi == iri && predikat.verdi == egenskap && objekt.slag == "Literal" && objekt.språk == Just "nb" then
                    Just objekt.verdi

                else
                    Nothing
            )
        |> List.head


navn : Graf -> String -> String
navn graf iri =
    lesNorsk graf iri
        (if erEmne graf iri then
            skos ++ "prefLabel"

         else
            rdfs ++ "label"
        )
        |> Maybe.withDefault iri


beskrivelse : Graf -> String -> String
beskrivelse graf iri =
    lesNorsk graf iri
        (if erEmne graf iri then
            skos ++ "definition"

         else
            rdfs ++ "comment"
        )
        |> Maybe.withDefault ""


innkommende : Graf -> String -> String -> List String
innkommende graf egenskap iri =
    graf.utsagn
        |> List.filterMap
            (\{ subjekt, predikat, objekt } ->
                if subjekt.slag == "NamedNode" && predikat.verdi == egenskap && objekt.slag == "NamedNode" && objekt.verdi == iri then
                    Just subjekt.verdi

                else
                    Nothing
            )


objekter : Graf -> String -> String -> List String
objekter graf egenskap iri =
    graf.utsagn
        |> List.filterMap
            (\{ subjekt, predikat, objekt } ->
                if subjekt.slag == "NamedNode" && subjekt.verdi == iri && predikat.verdi == egenskap && objekt.slag == "NamedNode" then
                    Just objekt.verdi

                else
                    Nothing
            )


emneRot : Graf -> List String
emneRot graf =
    objekter graf (skos ++ "hasTopConcept") "https://ontologi.no/tema/emner"


utenEmne : Graf -> List Sidelenke -> List String
utenEmne graf sider =
    sider
        |> List.filter (\side -> not side.erEmne && List.isEmpty (objekter graf emneEgenskap side.iri))
        |> List.map .iri


emneBarn : Graf -> String -> List String
emneBarn graf iri =
    innkommende graf (skos ++ "broader") iri
        ++ innkommende graf emneEgenskap iri
        |> List.filter (\id -> Dict.member id graf.sider)


overklasser : Graf -> String -> List String
overklasser graf =
    objekter graf (rdfs ++ "subClassOf")


underklasser : Graf -> String -> List String
underklasser graf =
    innkommende graf (rdfs ++ "subClassOf")


alleVia : (String -> List String) -> String -> Set String
alleVia naboer start =
    let
        besøk iri sett =
            if Set.member iri sett then
                sett

            else
                List.foldl besøk (Set.insert iri sett) (naboer iri)
    in
    besøk start Set.empty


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


type alias Diagram =
    { noder : List { id : String, navn : String, sti : String }, kanter : List Kant }


diagramFor : Graf -> String -> Diagram
diagramFor graf tema =
    alleVia (innkommende graf (skos ++ "broader")) tema
        |> Set.toList
        |> List.concatMap (innkommende graf emneEgenskap)
        |> Set.fromList
        |> lagDiagram graf


heltDiagram : Graf -> Diagram
heltDiagram graf =
    Dict.values graf.sider
        |> List.filter (not << .erEmne)
        |> List.map .iri
        |> Set.fromList
        |> lagDiagram graf


lagDiagram : Graf -> Set String -> Diagram
lagDiagram graf klasser =
    let
        relasjoner =
            graf.utsagn
                |> List.filterMap
                    (\{ subjekt, predikat, objekt } ->
                        if predikat.verdi == "http://www.w3.org/1999/02/22-rdf-syntax-ns#type" && objekt.verdi == "http://www.w3.org/2002/07/owl#ObjectProperty" then
                            Just subjekt.verdi

                        else
                            Nothing
                    )
                |> List.concatMap
                    (\egenskap ->
                        objekter graf (rdfs ++ "domain") egenskap
                            |> List.concatMap
                                (\fra ->
                                    List.map (\til -> { fra = fra, til = til, navn = navn graf egenskap, arv = False })
                                        (verdityper graf egenskap)
                                )
                    )

        arv =
            Dict.values graf.sider
                |> List.filter (not << .erEmne)
                |> List.concatMap
                    (\side ->
                        List.map (\forelder -> { fra = side.iri, til = forelder, navn = "er en type", arv = True })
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
