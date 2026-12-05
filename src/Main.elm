module Main exposing (main)

import Browser
import Html exposing (Html, a, h1, main_, p, text)
import Html.Attributes exposing (href)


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


main : Program (List Utsagn) (List Utsagn) Never
main =
    Browser.element
        { init = \utsagn -> ( utsagn, Cmd.none )
        , view = visPerson
        , update = \melding _ -> never melding
        , subscriptions = \_ -> Sub.none
        }


person : String
person =
    "https://ontologi.no/begrep/person"


lesNorsk : String -> String -> List Utsagn -> Maybe String
lesNorsk iri egenskap =
    List.filterMap
        (\{ subjekt, predikat, objekt } ->
            if subjekt.slag == "NamedNode"
                && subjekt.verdi == iri
                && predikat.verdi == "http://www.w3.org/2000/01/rdf-schema#" ++ egenskap
                && objekt.slag == "Literal"
                && objekt.språk == Just "nb"
            then
                Just objekt.verdi

            else
                Nothing
        )
        >> List.head


visPerson : List Utsagn -> Html Never
visPerson utsagn =
    main_ []
        [ h1 [] [ text (Maybe.withDefault "Person" (lesNorsk person "label" utsagn)) ]
        , p [] [ text (Maybe.withDefault "Ingen beskrivelse på bokmål." (lesNorsk person "comment" utsagn)) ]
        , p [] [ text ("IRI: " ++ person) ]
        , p [] [ a [ href "/begrep/person.ttl" ] [ text "Last ned Turtle" ] ]
        ]
