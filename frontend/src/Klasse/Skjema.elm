module Klasse.Skjema exposing (jsonSchema, openApi)

import Json.Encode as E exposing (Value)
import Klasse.Modell exposing (Felt, Klasse, Type(..))


ref : String -> String -> Value
ref prefiks navn =
    E.object [ ( "$ref", E.string (prefiks ++ navn) ) ]


typefelter : String -> Type -> List ( String, Value )
typefelter prefiks type_ =
    case type_ of
        Referanse navn ->
            [ ( "$ref", E.string (prefiks ++ navn) ) ]

        Datatype iri _ jsonType format ->
            [ ( "type", E.string jsonType ), ( "x-rdf-datatype", E.string iri ) ]
                ++ (format |> Maybe.map (\f -> [ ( "format", E.string f ) ]) |> Maybe.withDefault [])

        Ukjent iri _ ->
            [ ( "type", E.string "string" ), ( "x-rdf-datatype", E.string iri ) ]


beskrivelse : Maybe String -> List ( String, Value )
beskrivelse tekst =
    tekst |> Maybe.map (\s -> [ ( "description", E.string s ) ]) |> Maybe.withDefault []


egenskap : String -> Felt -> ( String, Value )
egenskap prefiks felt =
    let
        verdi =
            case List.map (typefelter prefiks) felt.typer of
                [] ->
                    []

                [ type_ ] ->
                    type_

                typer ->
                    [ ( "allOf", E.list E.object typer ) ]

        skjema =
            if felt.flere then
                [ ( "type", E.string "array" ), ( "items", E.object verdi ) ]

            else
                verdi
    in
    ( felt.navn, E.object (beskrivelse felt.beskrivelse ++ skjema) )


skjemaer : String -> List Klasse -> Value
skjemaer prefiks klasser =
    let
        definisjon klasse =
            let
                arv =
                    if List.isEmpty klasse.foreldre then
                        []

                    else
                        [ ( "allOf", E.list (ref prefiks) klasse.foreldre ) ]
            in
            ( klasse.navn
            , E.object
                ([ ( "type", E.string "object" ), ( "properties", E.object (List.map (egenskap prefiks) klasse.felt) ) ]
                    ++ beskrivelse klasse.beskrivelse
                    ++ arv
                )
            )
    in
    E.object (List.map definisjon klasser)


jsonSchema : String -> List Klasse -> String
jsonSchema navn klasser =
    E.object
        [ ( "$schema", E.string "https://json-schema.org/draft/2020-12/schema" )
        , ( "title", E.string navn )
        , ( "$ref", E.string ("#/$defs/" ++ navn) )
        , ( "$defs", skjemaer "#/$defs/" klasser )
        ]
        |> E.encode 2


openApi : String -> List Klasse -> String
openApi navn klasser =
    E.object
        [ ( "openapi", E.string "3.1.1" )
        , ( "info", E.object [ ( "title", E.string navn ), ( "version", E.string "1.0.0" ) ] )
        , ( "paths", E.object [] )
        , ( "components", E.object [ ( "schemas", skjemaer "#/components/schemas/" klasser ) ] )
        ]
        |> E.encode 2
