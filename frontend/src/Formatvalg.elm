module Formatvalg exposing (Format, klasse, view)

import Html exposing (Html, button, code, details, div, pre, summary, text)
import Html.Attributes exposing (attribute, type_)
import Html.Events exposing (onClick)


type alias Format =
    { navn : String, kode : () -> String }


view : String -> (String -> msg) -> String -> List Format -> List (Html msg)
view =
    visMed (\format -> [ kodeblokk (format.kode ()) ])


klasse : String -> (String -> msg) -> String -> List Format -> List (Html msg)
klasse =
    visMed
        (\format ->
            if format.navn == "Turtle" then
                visTurtle (format.kode ())

            else
                [ kodeblokk (format.kode ()) ]
        )


visMed : (Format -> List (Html msg)) -> String -> (String -> msg) -> String -> List Format -> List (Html msg)
visMed visKode etikett velg foretrukket formater =
    let
        valgt =
            case List.filter (\format -> format.navn == foretrukket) formater of
                format :: _ ->
                    format

                [] ->
                    List.head formater |> Maybe.withDefault { navn = "", kode = always "" }

        knapp format =
            button
                [ type_ "button"
                , attribute "aria-pressed" (if format.navn == valgt.navn then "true" else "false")
                , onClick (velg format.navn)
                ]
                [ text format.navn ]
    in
    [ div [ attribute "role" "group", attribute "aria-label" etikett ]
        (List.map knapp formater)
    ]
        ++ visKode valgt


kodeblokk : String -> Html msg
kodeblokk innhold =
    pre [] [ code [] [ text innhold ] ]


visTurtle : String -> List (Html msg)
visTurtle innhold =
    let
        ( prefikser, utsagn ) =
            innhold
                |> String.lines
                |> List.partition (String.trimLeft >> String.startsWith "@prefix ")
    in
    if List.isEmpty prefikser then
        [ kodeblokk innhold ]

    else
        [ details []
            [ summary [] [ text "Vis prefikser" ]
            , kodeblokk (String.join "\n" prefikser)
            ]
        , kodeblokk (String.trimLeft (String.join "\n" utsagn))
        ]
