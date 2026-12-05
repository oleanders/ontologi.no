module Eksempler exposing (Eksempel, view)

import Dict exposing (Dict)
import Html exposing (Html, button, code, div, h2, h3, p, pre, text)
import Html.Attributes exposing (attribute, type_)
import Html.Events exposing (onClick)


type alias Eksempel =
    { id : String
    , formater : List Eksempelformat
    }


type alias Eksempelformat =
    { navn : String
    , kode : String
    }


view : (String -> String -> msg) -> Dict String String -> List Eksempel -> List (Html msg)
view velg valgte eksempler =
    if List.isEmpty eksempler then
        []

    else
        [ h2 [] [ text "Eksempler" ]
        , p [] [ text "Eksemplene er fiktive. Forenklet YAML viser feltene uten å bevare alle RDF-datatyper." ]
        ]
            ++ List.map (visEksempel velg valgte) eksempler


visEksempel : (String -> String -> msg) -> Dict String String -> Eksempel -> Html msg
visEksempel velg valgte { id, formater } =
    let
        valgt =
            Dict.get id valgte
                |> Maybe.withDefault (List.head formater |> Maybe.map .navn |> Maybe.withDefault "")

        knapp format =
            button
                [ type_ "button"
                , attribute "aria-pressed" (if format.navn == valgt then "true" else "false")
                , onClick (velg id format.navn)
                ]
                [ text format.navn ]

        kode =
            List.filter (\format -> format.navn == valgt) formater
                |> List.head
                |> Maybe.map .kode
                |> Maybe.withDefault ""
    in
    div []
        [ h3 [] [ text ("Eksempel: " ++ id) ]
        , div [ attribute "role" "group", attribute "aria-label" ("Velg format for " ++ id) ]
            (List.intersperse (text " ") (List.map knapp formater))
        , pre [] [ code [] [ text kode ] ]
        ]
