module Main exposing (main)

import Browser
import Html exposing (Html, a, h1, main_, p, text)
import Html.Attributes exposing (href)


type alias Begrep =
    { navn : String
    , beskrivelse : String
    , iri : String
    }


main : Program Begrep Begrep Never
main =
    Browser.element
        { init = \begrep -> ( begrep, Cmd.none )
        , view = visBegrep
        , update = \melding _ -> never melding
        , subscriptions = \_ -> Sub.none
        }


visBegrep : Begrep -> Html Never
visBegrep begrep =
    main_ []
        [ h1 [] [ text begrep.navn ]
        , p [] [ text begrep.beskrivelse ]
        , p [] [ text ("IRI: " ++ begrep.iri) ]
        , p [] [ a [ href "/begrep/person.ttl" ] [ text "Last ned Turtle" ] ]
        ]
