module Temaoversikt exposing (view)

import Diagram
import Dict
import Html exposing (Html, a, div, h1, h2, header, li, main_, p, section, span, text, ul)
import Html.Attributes exposing (class, href)
import Rdf exposing (Graf, Sidelenke)
import SparqlHefte


view : msg -> Bool -> Graf -> Html msg
view åpne egen graf =
    let
        sider =
            Dict.values graf.sider

        temaer =
            sider |> List.filter .erEmne |> List.sortBy (.iri >> Rdf.navn graf)

        utenTema =
            Rdf.utenEmne graf sider
    in
    main_ []
        [ header [ class "oversiktshode" ]
            [ h1 [] [ text "Temaoversikt" ]
            , div [ class "oversiktsvalg" ]
                [ if egen then
                    text ""

                  else
                    a [ href "/egen-modell" ] [ text "Åpne egen modell" ]
                , SparqlHefte.åpner åpne "SPARQL"
                ]
            ]
        , div [ class "temaruter" ] (List.map (temarute graf) temaer)
        , if List.isEmpty utenTema then
            text ""

          else
            section [ class "uten-tema" ]
                [ h2 [] [ text (if List.isEmpty temaer then "Begreper" else "Uten tema") ]
                , lenkeliste graf utenTema
                ]
        , if List.isEmpty temaer && not (List.isEmpty utenTema) then
            let
                { noder, kanter } =
                    Rdf.diagramFor graf ""
            in
            section [] [ h2 [] [ text "Diagram" ], Diagram.view noder kanter ]

          else
            text ""
        ]


temarute : Graf -> Sidelenke -> Html msg
temarute graf tema =
    section [ class "temarute" ]
        [ h2 []
            [ a [ class "tematittel", href tema.sti, Html.Attributes.attribute "data-tema" tema.iri ]
                [ span [] [ text (Rdf.navn graf tema.iri) ] ]
            ]
        , p [] [ text (Rdf.beskrivelse graf tema.iri) ]
        , lenkeliste graf (Rdf.emneBarn graf tema.iri)
        ]


lenkeliste : Graf -> List String -> Html msg
lenkeliste graf irier =
    let
        rad side =
            li []
                [ a [ href side.sti ]
                    [ text (Rdf.navn graf side.iri)
                    , if side.erEmne then
                        span [ class "undertema" ] [ text "Undertema" ]

                      else
                        text ""
                    ]
                ]
    in
    irier
        |> List.sortBy (Rdf.navn graf)
        |> List.filterMap (\iri -> Dict.get iri graf.sider)
        |> List.map rad
        |> ul [ class "temalenker" ]
