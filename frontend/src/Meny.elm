module Meny exposing (underemner, view)

import Dict
import Html exposing (Html, a, details, div, li, nav, span, summary, text, ul)
import Html.Attributes exposing (attribute, class, href)
import Rdf exposing (Graf)
import Set exposing (Set)
import SparqlHefte


underemner : Graf -> String -> List (Html msg)
underemner graf iri =
    grener graf iri (Set.singleton iri) (Rdf.emneBarn graf iri)


grener : Graf -> String -> Set String -> List String -> List (Html msg)
grener graf gjeldende besøkt irier =
    let
        gren iri =
            let
                navn =
                    Rdf.navn graf iri

                lenke =
                    case Dict.get iri graf.sider of
                        Just side ->
                            a
                                [ href side.sti
                                , attribute "aria-current" (if iri == gjeldende then "page" else "false")
                                ]
                                [ text navn ]

                        Nothing ->
                            span [] [ text navn ]

                barn =
                    grener graf gjeldende (Set.insert iri besøkt) (Rdf.emneBarn graf iri)
            in
            li [] (lenke :: barneliste barn)
    in
    irier
        |> List.filter (\iri -> not (Set.member iri besøkt))
        |> List.sortBy (Rdf.navn graf)
        |> List.map gren


barneliste : List (Html msg) -> List (Html msg)
barneliste barn =
    if List.isEmpty barn then
        []

    else
        [ ul [] barn ]


view : msg -> String -> Graf -> String -> Html msg
view åpne forside graf gjeldende =
    let
        røtter =
            grener graf gjeldende Set.empty

        utenTema =
            Rdf.utenEmne graf (Dict.values graf.sider)
                |> røtter
                |> barneliste

        grupper =
            røtter (Rdf.emneRot graf)
                ++ (if List.isEmpty utenTema then
                        []

                    else
                        [ li [] (span [] [ text "Uten tema" ] :: utenTema) ]
                   )
    in
    nav [ class "sidemeny", attribute "aria-label" "Hovedmeny" ]
        [ a [ href forside ] [ text "Temaoversikt" ]
        , details []
            [ summary [] [ text "Meny" ]
            , div [ class "menyark" ]
                [ ul [ class "menygrupper" ] grupper
                , SparqlHefte.åpner åpne "SPARQL"
                ]
            ]
        ]
