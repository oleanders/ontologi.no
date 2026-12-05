module Main exposing (main)

import Browser
import Html exposing (Html, a, h1, h2, li, main_, nav, p, text, ul)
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


type alias Side =
    { iri : String
    , utsagn : List Utsagn
    }


main : Program Side Side Never
main =
    Browser.element
        { init = \side -> ( side, Cmd.none )
        , view = visBegrep
        , update = \melding _ -> never melding
        , subscriptions = \_ -> Sub.none
        }


begrepsiri : String
begrepsiri =
    "https://ontologi.no/begrep/"


rdfs : String
rdfs =
    "http://www.w3.org/2000/01/rdf-schema#"


lesNorsk : String -> String -> List Utsagn -> Maybe String
lesNorsk iri egenskap =
    List.filterMap
        (\{ subjekt, predikat, objekt } ->
            if subjekt.slag == "NamedNode"
                && subjekt.verdi == iri
                && predikat.verdi == rdfs ++ egenskap
                && objekt.slag == "Literal"
                && objekt.språk == Just "nb"
            then
                Just objekt.verdi

            else
                Nothing
        )
        >> List.head


visBegrep : Side -> Html Never
visBegrep { iri, utsagn } =
    let
        navn elt =
            Maybe.withDefault elt (lesNorsk elt "label" utsagn)

        beskrivelse elt =
            Maybe.withDefault "" (lesNorsk elt "comment" utsagn)

        egenskaper =
            List.filter
                (\{ predikat, objekt } -> predikat.verdi == rdfs ++ "domain" && objekt.verdi == iri)
                utsagn

        visEgenskap { subjekt } =
            li [] [ text (navn subjekt.verdi ++ ": " ++ beskrivelse subjekt.verdi) ]
    in
    main_ []
        [ nav []
            [ a [ href "/begrep/person" ] [ text "Person" ]
            , text " | Landbruk / Sauehold: "
            , a [ href "/begrep/besetning" ] [ text "Besetning" ]
            , text " · "
            , a [ href "/begrep/sau" ] [ text "Sau" ]
            ]
        , h1 [] [ text (navn iri) ]
        , p [] [ text (beskrivelse iri) ]
        , h2 [] [ text "Egenskaper" ]
        , ul [] (List.map visEgenskap egenskaper)
        , p [] [ text ("IRI: " ++ iri) ]
        , p []
            [ a [ href (String.replace begrepsiri "/begrep/" iri ++ ".ttl") ] [ text "Turtle for begrepet" ]
            , text " · "
            , a [ href "/ontologi.ttl" ] [ text "Hele ontologien i Turtle" ]
            ]
        ]
