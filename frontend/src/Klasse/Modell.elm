module Klasse.Modell exposing (Felt, Klasse, Type(..), klasser, typenavn)

import Dict
import Rdf exposing (Graf, lokalnavn, xsd)
import Set


type Type
    = Referanse String
    | Datatype String String String (Maybe String)
    | Ukjent String String


typenavn : Type -> String
typenavn type_ =
    case type_ of
        Referanse navn ->
            navn

        Datatype _ navn _ _ ->
            navn

        Ukjent _ navn ->
            navn


type alias Felt =
    { iri : String, navn : String, beskrivelse : Maybe String, typer : List Type, flere : Bool }


type alias Klasse =
    { iri : String, navn : String, beskrivelse : Maybe String, foreldre : List String, felt : List Felt }


erKlasse : Graf -> String -> Bool
erKlasse graf iri =
    case Dict.get iri graf.sider of
        Just side ->
            not side.erEmne

        Nothing ->
            False


verditype : Graf -> (String -> String) -> String -> Type
verditype graf navnFor iri =
    let
        kortnavn =
            lokalnavn iri
    in
    if erKlasse graf iri then
        Referanse (navnFor iri)

    else if String.startsWith xsd iri then
        case kortnavn of
            "string" ->
                Datatype iri "string" "string" Nothing

            "date" ->
                Datatype iri "date" "string" (Just "date")

            "dateTime" ->
                Datatype iri "datetime" "string" (Just "date-time")

            "decimal" ->
                Datatype iri "decimal" "number" Nothing

            "integer" ->
                Datatype iri "integer" "integer" Nothing

            "boolean" ->
                Datatype iri "boolean" "boolean" Nothing

            _ ->
                Ukjent iri (navnFor iri)

    else
        Ukjent iri (navnFor iri)


-- Skjemanavn må også være unike når to navnerom deler samme lokale navn.
skjemanavn : Set.Set String -> Dict.Dict String String
skjemanavn irier =
    let
        gyldig tegn =
            Char.isAlphaNum tegn || List.member tegn [ '.', '-', '_' ]

        registrer iri ( brukte, register ) =
            let
                basis =
                    String.map (\c -> if gyldig c then c else '_') (lokalnavn iri)

                ledig forslag nummer =
                    if Set.member forslag brukte then
                        ledig (basis ++ "_" ++ String.fromInt nummer) (nummer + 1)

                    else
                        forslag

                navn =
                    ledig basis 2
            in
            ( Set.insert navn brukte, Dict.insert iri navn register )
    in
    Set.foldl registrer ( Set.empty, Dict.empty ) irier |> Tuple.second


klasser : Graf -> String -> { rotnavn : String, klasser : List Klasse }
klasser graf rot =
    let
        beskrivelse iri =
            case Rdf.beskrivelse graf iri of
                "" -> Nothing
                tekst -> Just tekst

        foreldre iri =
            List.filter (erKlasse graf) (Rdf.overklasser graf iri)

        naboer iri =
            foreldre iri
                ++ (Rdf.direkteEgenskaper graf iri
                        |> List.concatMap (Rdf.verdityper graf)
                        |> List.filter (erKlasse graf)
                   )

        klasseIrier =
            Rdf.alleVia naboer rot

        feltIrier =
            Set.toList klasseIrier |> List.concatMap (Rdf.direkteEgenskaper graf) |> Set.fromList

        typeIrier =
            Set.toList feltIrier |> List.concatMap (Rdf.verdityper graf) |> Set.fromList

        navn =
            skjemanavn (Set.union klasseIrier (Set.union feltIrier typeIrier))

        navnFor iri =
            Dict.get iri navn |> Maybe.withDefault (lokalnavn iri)

        felt iri =
            { iri = iri
            , navn = navnFor iri
            , beskrivelse = beskrivelse iri
            , typer = List.map (verditype graf navnFor) (Rdf.verdityper graf iri)
            , flere =
                Rdf.objekter graf "http://www.w3.org/1999/02/22-rdf-syntax-ns#type" iri
                    |> List.member "http://www.w3.org/2002/07/owl#FunctionalProperty"
                    |> not
            }

        klasse iri =
            Klasse iri (navnFor iri) (beskrivelse iri) (List.map navnFor (foreldre iri)) (List.map felt (Rdf.direkteEgenskaper graf iri))
    in
    { rotnavn = navnFor rot, klasser = Set.toList klasseIrier |> List.map klasse }
