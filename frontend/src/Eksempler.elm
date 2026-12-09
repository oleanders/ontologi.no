module Eksempler exposing (Eksempel, view)

import Formatvalg exposing (Format)
import Html exposing (Html, code, div, h2, h3, p, pre, text)


type alias Eksempel =
    { id : String
    , formater : List Format
    }


view : (String -> msg) -> String -> List Eksempel -> List (Html msg)
view velg format eksempler =
    if List.isEmpty eksempler then
        []

    else
        [ h2 [] [ text "Eksempler" ]
        , p [] [ text "Eksemplene og API-et er fiktive. I JSON og forenklet YAML er feltverdiene gjengitt som tekst." ]
        ]
            ++ List.map (visEksempel velg format) eksempler


visEksempel : (String -> msg) -> String -> Eksempel -> Html msg
visEksempel velg foretrukket { id, formater } =
    let
        eksempelsvar =
            if foretrukket == "cURL" then
                formater
                    |> List.filter (\format -> format.navn == "JSON")
                    |> List.map
                        (\format ->
                            Html.figure []
                                [ Html.figcaption [] [ text "Eksempelsvar" ]
                                , pre [] [ code [] [ text format.kode ] ]
                                ]
                        )

            else
                []

    in
    div []
        ([ h3 [] [ text ("Eksempel: " ++ id) ] ]
            ++ Formatvalg.view ("Velg format for " ++ id) velg foretrukket formater
            ++ eksempelsvar
        )
