module Toppfelt exposing (Variant(..), trekkReplikk, view)

import Html exposing (Html, a, div, em, header, p, span, text)
import Html.Attributes exposing (attribute, class, classList, href, id)
import Random


type Variant
    = Stort (Maybe String)
    | Kompakt


førsteReplikk : String
førsteReplikk =
    "Sjef! Vi har funnet en kobling!"


replikker : List String
replikker =
    [ førsteReplikk
    , "Imens, i en helt annen klasse …"
    , "Psst! Det går en strek mellom oss."
    , "Hvem er det du kaller en egenskap?!"
    , "Se! Enda en sammenheng!"
    , "I neste rute … et nytt begrep!"
    , "Aha! Så det er sånn de henger sammen!"
    , "Hvem har satt hjul på begrepet mitt?!"
    , "Alt gikk etter planen. Helt til noen tegnet en pil tilbake."
    , "Slipp meg inn! Jeg står i modellen!"
    , "Alle som tilhører klassen, rekker opp en egenskap!"
    , "Pil til høyre, sa jeg. *Din* høyre!"
    , "Jaså, så det er *du* som peker på meg."
    , "Du kan gjemme deg bak et nytt navn. Men jeg kjenner igjen pila di."
    , "Nå har du tegnet rundt grøten igjen."
    , "Et navn i tre deler? Vi må ha en rute til!"
    ]


trekkReplikk : Maybe String -> Random.Generator String
trekkReplikk forrige =
    case List.filter (\replikk -> Just replikk /= forrige) replikker of
        første :: resten ->
            Random.uniform første resten

        [] ->
            Random.constant førsteReplikk


view : String -> Variant -> Html msg
view forside variant =
    header [ classList [ ( "toppfelt", True ), ( "toppfelt--kompakt", variant == Kompakt ) ] ]
        [ div [ class "toppfelt-innhold" ]
            [ a [ class "ordmerke", href forside, attribute "aria-label" "Ontologi.no – forsiden" ]
                [ text "ONTOLOGI"
                , span [ class "ordmerke-punktum" ] [ text "." ]
                , span [ class "ordmerke-tld" ] [ text "NO" ]
                ]
            , case variant of
                Stort (Just tekst) ->
                    visReplikk tekst

                _ ->
                    text ""
            ]
        ]


visReplikk : String -> Html msg
visReplikk replikk =
    p [ id "replikk" ]
        (case String.split "*" replikk of
            [ før, uthevet, etter ] ->
                [ text før, em [] [ text uthevet ], text etter ]

            _ ->
                [ text replikk ]
        )
