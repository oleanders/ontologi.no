module Begrepsside exposing (Side, view)

import Diagram
import Dict exposing (Dict)
import Eksempler exposing (Eksempel)
import Html exposing (Html, a, code, details, h1, h2, li, main_, nav, p, pre, summary, text, ul)
import Html.Attributes exposing (href)
import Rdf exposing (Graf, Sidelenke)
import Set exposing (Set)
import Sparql


type alias Side =
    { iri : String
    , turtleSti : String
    , sider : List Sidelenke
    , eksempler : List Eksempel
    }


lenke : Graf -> String -> Html msg
lenke graf iri =
    case Dict.get iri graf.sider of
        Just side ->
            a [ href side.sti ] [ text (Rdf.navn graf iri) ]

        Nothing ->
            text (Rdf.navn graf iri)


visEmne : Graf -> Set String -> String -> Html msg
visEmne graf forfedre iri =
    let
        besøkt =
            Set.insert iri forfedre

        under =
            Rdf.emneBarn graf iri |> List.filter (\id -> not (Set.member id besøkt))
    in
    li []
        (lenke graf iri
            :: (if List.isEmpty under then
                    []

                else
                    [ ul [] (List.map (visEmne graf besøkt) under) ]
               )
        )


view : (String -> String -> msg) -> Dict String String -> Graf -> Side -> Html msg
view velgFormat valgteFormater graf { iri, turtleSti, sider, eksempler } =
    let
        erEmne =
            Dict.get iri graf.sider |> Maybe.map .erEmne |> Maybe.withDefault False

        meny =
            List.map (\id -> li [] [ lenke graf id ]) (Rdf.utenEmne graf sider)
                ++ List.map (visEmne graf Set.empty) (Rdf.emneRot graf)
                ++ [ li [] [ a [ href "/sparql" ] [ text "SPARQL" ] ] ]

        visEgenskap id =
            li [] [ text (Rdf.navn graf id ++ ": " ++ Rdf.beskrivelse graf id) ]

        egenskaper tittel liste =
            [ h2 [] [ text tittel ], ul [] (List.map visEgenskap liste) ]

        innhold =
            if erEmne then
                let
                    { noder, kanter } =
                        Rdf.diagramFor graf iri
                in
                [ h2 [] [ text "Underemner og begreper" ]
                , ul [] (List.map (visEmne graf (Set.singleton iri)) (List.filter ((/=) iri) (Rdf.emneBarn graf iri)))
                , h2 [] [ text "Diagram" ]
                , p [] [ text "Begreper i temaet og underemnene, med relasjoner og nærmeste naboer." ]
                , Diagram.view noder kanter
                ]

            else
                let
                    arvede =
                        Rdf.arvedeEgenskaper graf iri
                in
                List.map (\id -> p [] [ text "Underklasse av: ", lenke graf id ]) (Rdf.overklasser graf iri)
                    ++ egenskaper "Egenskaper" (Rdf.direkteEgenskaper graf iri)
                    ++ (if List.isEmpty arvede then
                            []

                        else
                            egenskaper "Arvede egenskaper" arvede
                       )

        spørreLenke =
            Dict.get iri graf.sider
                |> Maybe.map
                    (\side ->
                        details []
                            [ summary [] [ text "SPARQL for denne siden" ]
                            , p [] [ a [ href ("/sparql#" ++ side.sti) ] [ text "Åpne i SPARQL" ] ]
                            , pre [ Html.Attributes.style "overflow-x" "auto" ] [ code [] [ text (Sparql.forSide side) ] ]
                            ]
                    )
                |> Maybe.withDefault (text "")
    in
    main_ []
        ([ nav [] [ ul [] meny ]
         , h1 [] [ text (Rdf.navn graf iri) ]
         , p [] [ text (Rdf.beskrivelse graf iri) ]
         , spørreLenke
         ]
            ++ innhold
            ++ Eksempler.view velgFormat valgteFormater eksempler
            ++ [ p [] [ text ("IRI: " ++ iri) ]
               , p []
                    [ a [ href turtleSti ] [ text "Turtle for denne siden" ]
                    , text " · "
                    , a [ href "/ontologi.ttl" ] [ text "Hele ontologien i Turtle" ]
                    ]
               ]
        )
