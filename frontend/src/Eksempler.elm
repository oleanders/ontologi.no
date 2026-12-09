module Eksempler exposing (Eksempel, formater, view)

import Eksempel.Data as Data
import Eksempel.Markering as Markering
import Eksempel.Serialisering as Serialisering
import Json.Encode as E
import Formatvalg exposing (Format)
import Html exposing (Html, code, div, h2, h3, p, pre, text)


type alias Eksempel =
    Data.Eksempel


formater : (String -> String) -> Eksempel -> List Format
formater navn eksempel =
    let
        html format =
            \() -> Markering.kode format navn eksempel.noder
    in
    [ Format "Uten markering" (html Markering.Html)
    , Format "Microdata" (html Markering.Microdata)
    , Format "RDFa" (html Markering.Rdfa)
    , Format "JSON-LD" (\() -> E.encode 2 (Serialisering.jsonLd eksempel.noder))
    , Format "Turtle" (always eksempel.turtle)
    , Format "Forenklet YAML" (\() -> Serialisering.yaml eksempel.noder)
    , Format "JSON" (\() -> E.encode 2 (Serialisering.json eksempel.noder))
    , Format "OpenAPI" (\() -> E.encode 2 (Serialisering.api eksempel))
    , Format "cURL" (\() -> Serialisering.curl eksempel.id)
    ]


view : (String -> String) -> (String -> msg) -> String -> List Eksempel -> List (Html msg)
view navn velg format eksempler =
    if List.isEmpty eksempler then
        []

    else
        [ h2 [] [ text "Eksempler" ]
        , p [] [ text "Eksemplene og API-et er fiktive. I JSON og forenklet YAML er feltverdiene gjengitt som tekst." ]
        ]
            ++ List.map (visEksempel navn velg format) eksempler


visEksempel : (String -> String) -> (String -> msg) -> String -> Eksempel -> Html msg
visEksempel navn velg foretrukket eksempel =
    let
        faner =
            formater navn eksempel

        eksempelsvar =
            if foretrukket == "cURL" then
                faner
                    |> List.filter (\format -> format.navn == "JSON")
                    |> List.map
                        (\format ->
                            Html.figure []
                                [ Html.figcaption [] [ text "Eksempelsvar" ]
                                , pre [] [ code [] [ text (format.kode ()) ] ]
                                ]
                        )

            else
                []

    in
    div []
        ([ h3 [] [ text ("Eksempel: " ++ eksempel.id) ] ]
            ++ Formatvalg.view ("Velg format for " ++ eksempel.id) velg foretrukket faner
            ++ eksempelsvar
        )
