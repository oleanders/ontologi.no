module Klasse.Linkml exposing (kode)

import Dict
import Json.Encode as E
import Klasse.Modell exposing (Felt, Klasse, Type(..), typenavn)
import Rdf exposing (begrep, lokalnavn)



-- LinkML bruker nøstede oppslag. Siter skalarer med JSON-syntaks, som også er gyldig YAML.


type Verdi
    = Skalar E.Value
    | Oppslag (List ( String, Verdi ))


streng : String -> Verdi
streng =
    Skalar << E.string


yaml : Int -> List ( String, Verdi ) -> String
yaml innrykk felter =
    let
        linje ( navn, verdi ) =
            let
                nøkkel =
                    E.encode 0 (E.string navn)

                start =
                    String.repeat innrykk " " ++ nøkkel ++ ":"
            in
            case verdi of
                Skalar v ->
                    start ++ " " ++ E.encode 0 v

                Oppslag [] ->
                    start ++ " {}"

                Oppslag barn ->
                    start ++ "\n" ++ yaml (innrykk + 2) barn
    in
    List.map linje felter |> String.join "\n"


beskrivelse : Maybe String -> List ( String, Verdi )
beskrivelse =
    Maybe.map (\s -> [ ( "description", streng s ) ]) >> Maybe.withDefault []


attributt : (String -> String) -> Felt -> ( String, Verdi )
attributt somUri felt =
    let
        typer =
            case List.map typenavn felt.typer of
                [] ->
                    []

                [ navn ] ->
                    [ ( "range", streng navn ) ]

                navn :: resten ->
                    [ ( "range", streng navn )
                    , ( "all_of", Skalar (E.list (\s -> E.object [ ( "range", E.string s ) ]) (navn :: resten)) )
                    ]
    in
    ( felt.navn
    , Oppslag
        ([ ( "slot_uri", streng (somUri felt.iri) ), ( "multivalued", Skalar (E.bool felt.flere) ) ]
            ++ beskrivelse felt.beskrivelse
            ++ typer
        )
    )


klassefelt : (String -> String) -> Klasse -> ( String, Verdi )
klassefelt somUri klasse =
    let
        arv =
            case klasse.foreldre of
                [] ->
                    []

                [ første ] ->
                    [ ( "is_a", streng første ) ]

                første :: resten ->
                    [ ( "is_a", streng første ), ( "mixins", Skalar (E.list E.string resten) ) ]
    in
    ( klasse.navn
    , Oppslag
        ([ ( "class_uri", streng (somUri klasse.iri) ) ]
            ++ beskrivelse klasse.beskrivelse
            ++ arv
            ++ [ ( "attributes", Oppslag (List.map (attributt somUri) klasse.felt) ) ]
        )
    )


kode : String -> String -> List Klasse -> String
kode iri rotnavn klasser =
    let
        navnerom =
            if lokalnavn iri == iri then
                iri

            else
                String.dropRight (String.length (lokalnavn iri)) iri

        prefiks =
            if navnerom == begrep then
                "begrep"

            else
                "modell"

        somUri id =
            if String.startsWith navnerom id && id == navnerom ++ lokalnavn id then
                prefiks ++ ":" ++ lokalnavn id

            else
                id

        ukjent type_ =
            case type_ of
                Ukjent uri navn ->
                    Just ( navn, Oppslag [ ( "typeof", streng "string" ), ( "uri", streng uri ) ] )

                _ ->
                    Nothing

        ekstraTyper =
            klasser |> List.concatMap .felt |> List.concatMap .typer |> List.filterMap ukjent |> Dict.fromList |> Dict.toList
    in
    yaml 0
        ([ ( "id", streng iri )
         , ( "name", streng rotnavn )
         , ( "prefixes", Oppslag [ ( prefiks, streng navnerom ), ( "linkml", streng "https://w3id.org/linkml/" ) ] )
         , ( "imports", Skalar (E.list E.string [ "linkml:types" ]) )
         , ( "default_prefix", streng prefiks )
         ]
            ++ (if List.isEmpty ekstraTyper then
                    []

                else
                    [ ( "types", Oppslag ekstraTyper ) ]
               )
            ++ [ ( "classes", Oppslag (List.map (klassefelt somUri) klasser) ) ]
        )
