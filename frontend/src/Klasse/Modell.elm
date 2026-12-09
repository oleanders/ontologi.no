module Klasse.Modell exposing (Felt, Klasse, Type(..), klasser, typenavn)

import Dict
import Rdf exposing (Graf, begrep, kort, xsd)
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
    { navn : String, beskrivelse : Maybe String, typer : List Type, flere : Bool }


type alias Klasse =
    { navn : String, beskrivelse : Maybe String, foreldre : List String, felt : List Felt }


erKlasse : Graf -> String -> Bool
erKlasse graf iri =
    case Dict.get iri graf.sider of
        Just side ->
            not side.erEmne

        Nothing ->
            False


verditype : Graf -> String -> Type
verditype graf iri =
    let
        kortnavn =
            iri |> String.replace "#" "/" |> String.split "/" |> List.reverse |> List.head |> Maybe.withDefault iri
    in
    if erKlasse graf iri then
        Referanse (kort iri)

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
                Ukjent iri kortnavn

    else
        Ukjent iri kortnavn


klasser : Graf -> String -> List Klasse
klasser graf rot =
    let
        beskrivelse iri =
            Rdf.lesNorsk graf iri "http://www.w3.org/2000/01/rdf-schema#comment"

        foreldre iri =
            List.filter (String.startsWith begrep) (Rdf.overklasser graf iri)

        felt iri =
            { navn = kort iri
            , beskrivelse = beskrivelse iri
            , typer = List.map (verditype graf) (Rdf.verdityper graf iri)
            , flere =
                Rdf.objekter graf "http://www.w3.org/1999/02/22-rdf-syntax-ns#type" iri
                    |> List.member "http://www.w3.org/2002/07/owl#FunctionalProperty"
                    |> not
            }

        naboer iri =
            foreldre iri
                ++ (Rdf.direkteEgenskaper graf iri
                        |> List.concatMap (Rdf.verdityper graf)
                        |> List.filter (erKlasse graf)
                   )

        klasse iri =
            Klasse (kort iri) (beskrivelse iri) (List.map kort (foreldre iri)) (List.map felt (Rdf.direkteEgenskaper graf iri))
    in
    Rdf.alleVia naboer rot |> Set.toList |> List.map klasse
