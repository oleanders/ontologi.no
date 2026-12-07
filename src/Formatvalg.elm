module Formatvalg exposing (Format, view)

import Html exposing (Html, button, code, div, pre, text)
import Html.Attributes exposing (attribute, type_)
import Html.Events exposing (onClick)


type alias Format =
    { navn : String, kode : String }


view : String -> (String -> msg) -> String -> List Format -> List (Html msg)
view etikett velg foretrukket formater =
    let
        valgt =
            case List.filter (\format -> format.navn == foretrukket) formater of
                format :: _ ->
                    format

                [] ->
                    List.head formater |> Maybe.withDefault { navn = "", kode = "" }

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
    , pre [] [ code [] [ text valgt.kode ] ]
    ]
