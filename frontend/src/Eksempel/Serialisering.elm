module Eksempel.Serialisering exposing (api, curl, json, jsonLd, yaml)

import Eksempel.Data exposing (Eksempel, Felt, Node)
import Json.Encode as E exposing (Value)
import Rdf exposing (Ledd, begrep, kort, xsd)
import Url


enEllerFlere : (a -> Value) -> List a -> Value
enEllerFlere kod verdier =
    case verdier of
        [ verdi ] ->
            kod verdi

        _ ->
            E.list kod verdier


grupper : Node -> List ( String, List Ledd )
grupper node =
    let
        leggTil : Felt -> List ( String, List Ledd ) -> List ( String, List Ledd )
        leggTil felt grupperte =
            case grupperte of
                [] ->
                    [ ( kort felt.iri, [ felt.objekt ] ) ]

                ( navn, verdier ) :: resten ->
                    if navn == kort felt.iri then
                        ( navn, verdier ++ [ felt.objekt ] ) :: resten

                    else
                        ( navn, verdier ) :: leggTil felt resten
    in
    List.foldl leggTil [] node.felter


felter : (Ledd -> Value) -> Node -> List ( String, Value )
felter kod node =
    grupper node |> List.map (Tuple.mapSecond (enEllerFlere kod))


modell : Node -> List ( String, Value )
modell node =
    ( "type", enEllerFlere (kort >> E.string) node.typer ) :: felter (.verdi >> E.string) node


json : List Node -> Value
json =
    enEllerFlere (modell >> E.object)


jsonLd : List Node -> Value
jsonLd noder =
    let
        objekt ledd =
            case ( ledd.slag, ledd.språk, ledd.datatype ) of
                ( "NamedNode", _, _ ) ->
                    E.object [ ( "@id", E.string ledd.verdi ) ]

                ( _, Just språk, _ ) ->
                    E.object [ ( "@value", E.string ledd.verdi ), ( "@language", E.string språk ) ]

                ( _, _, Just datatype ) ->
                    if datatype == xsd ++ "string" then
                        E.string ledd.verdi

                    else
                        E.object [ ( "@value", E.string ledd.verdi ), ( "@type", E.string datatype ) ]

                _ ->
                    E.string ledd.verdi

        nodefelt node =
            [ ( "@id", E.string node.id ), ( "@type", enEllerFlere (kort >> E.string) node.typer ) ] ++ felter objekt node

        innhold =
            case noder of
                [ node ] ->
                    nodefelt node

                _ ->
                    [ ( "@graph", E.list (nodefelt >> E.object) noder ) ]
    in
    E.object (( "@context", E.object [ ( "@vocab", E.string begrep ) ] ) :: innhold)


yaml : List Node -> String
yaml noder =
    let
        dokument node =
            (( "iri", E.string node.id ) :: modell node)
                |> List.map (\( navn, verdi ) -> navn ++ ": " ++ E.encode 0 verdi)
                |> String.join "\n"
    in
    List.map dokument noder |> String.join "\n---\n"


server : String
server =
    "https://api.example.org"


sti : String -> String
sti id =
    "/eksempler/" ++ String.replace "'" "%27" (Url.percentEncode id)


curl : String -> String
curl id =
    "curl -H 'Accept: application/json' '" ++ server ++ sti id ++ "'"


api : Eksempel -> Value
api { id, noder } =
    let
        typefelt navn =
            ( "type", E.string navn )

        tekst =
            E.object [ typefelt "string" ]

        felt flere =
            if flere then
                E.object [ typefelt "array", ( "items", tekst ) ]

            else
                tekst

        typeForFelt ( navn, verdier ) =
            ( navn, felt (List.length verdier /= 1) )

        skjema node =
            E.object
                [ typefelt "object"
                , ( "required", E.list E.string [ "type" ] )
                , ( "properties"
                  , E.object
                        (( "type", felt (List.length node.typer /= 1) )
                            :: List.map typeForFelt (grupper node)
                        )
                  )
                ]

        responsSkjema =
            case noder of
                [ node ] ->
                    skjema node

                _ ->
                    E.object [ typefelt "array", ( "items", E.object [ ( "anyOf", E.list skjema noder ) ] ) ]

        respons =
            E.object
                [ ( "description", E.string "Eksempeldata fra modellen" )
                , ( "content", E.object [ ( "application/json", E.object [ ( "schema", responsSkjema ), ( "example", json noder ) ] ) ] )
                ]

        get =
            E.object [ ( "summary", E.string ("Hent eksemplet " ++ id) ), ( "responses", E.object [ ( "200", respons ) ] ) ]
    in
    E.object
        [ ( "openapi", E.string "3.1.1" )
        , ( "info", E.object [ ( "title", E.string ("Eksempel-API for " ++ id) ), ( "version", E.string "1.0.0" ) ] )
        , ( "servers", E.list E.object [ [ ( "url", E.string server ) ] ] )
        , ( "paths", E.object [ ( sti id, E.object [ ( "get", get ) ] ) ] )
        ]
