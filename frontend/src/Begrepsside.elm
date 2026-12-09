module Begrepsside exposing (Side, forside, view)

import Diagram
import Dict
import Eksempler exposing (Eksempel)
import Formatvalg exposing (Format)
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
    , klasseskjemaer : List Format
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


forside : Graf -> Html msg
forside graf =
    let
        sider =
            Dict.values graf.sider

        sorter =
            List.sortBy (Rdf.navn graf)

        gruppe overskrift barn =
            Html.section [ Html.Attributes.class "temarute" ]
                [ h2 [] [ overskrift ]
                , ul [] (List.map (\id -> li [] [ lenke graf id ]) (sorter barn))
                ]

        temaer =
            sider |> List.filter .erEmne |> List.map .iri |> sorter

        utenTema =
            Rdf.utenEmne graf sider
    in
    main_ []
        ([ nav [] [ a [ href "/" ] [ text "Temaoversikt" ], a [ href "/sparql" ] [ text "SPARQL" ] ]
         , h1 [] [ text "Temaoversikt" ]
         ]
            ++ List.map (\id -> gruppe (lenke graf id) (Rdf.emneBarn graf id)) temaer
            ++ (if List.isEmpty utenTema then
                    []

                else
                    [ gruppe (text "Uten tema") utenTema ]
               )
        )


view : (String -> msg) -> (String -> msg) -> { eksempel : String, klasse : String } -> Graf -> Side -> Html msg
view velgEksempel velgKlasse format graf { iri, turtleSti, sider, eksempler, klasseskjemaer } =
    let
        erEmne =
            Dict.get iri graf.sider |> Maybe.map .erEmne |> Maybe.withDefault False

        meny =
            List.map (\id -> li [] [ lenke graf id ]) (Rdf.utenEmne graf sider)
                ++ List.map (visEmne graf Set.empty) (Rdf.emneRot graf)
                ++ [ li [] [ a [ href "/sparql" ] [ text "SPARQL" ] ] ]

        visVerditype iriType =
            let
                xsd =
                    "http://www.w3.org/2001/XMLSchema#"
            in
            if String.startsWith xsd iriType then
                code [ Html.Attributes.class "verditype" ] [ text ("xsd:" ++ String.dropLeft (String.length xsd) iriType) ]

            else
                Html.span [ Html.Attributes.class "verditype" ] [ lenke graf iriType ]

        visEgenskap id =
            Html.div []
                [ Html.dt []
                    (Html.strong [] [ text (Rdf.navn graf id) ]
                        :: List.map visVerditype (Rdf.verdityper graf id)
                    )
                , Html.dd [] [ text (Rdf.beskrivelse graf id) ]
                ]

        egenskaper tittel liste =
            if List.isEmpty liste then
                []

            else
                [ h2 [ Html.Attributes.id (String.toLower tittel |> String.replace " " "-") ] [ text tittel ]
                , Html.dl [ Html.Attributes.class "egenskapsliste" ] (List.map visEgenskap liste)
                ]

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
                List.map (\id -> p [] [ text "Underklasse av: ", lenke graf id ]) (Rdf.overklasser graf iri)
                    ++ egenskaper "Egenskaper" (Rdf.direkteEgenskaper graf iri)
                    ++ egenskaper "Arvede egenskaper" (Rdf.arvedeEgenskaper graf iri)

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
        ([ nav []
            [ a [ href "/" ] [ text "Temaoversikt" ]
            , details [] [ summary [] [ text "Meny" ], ul [] meny ]
            ]
         , p [ Html.Attributes.class "seriemerke" ]
            [ text
                (if erEmne then
                    "Tema"

                 else
                    "Begrep"
                )
            ]
         , h1 [] [ text (Rdf.navn graf iri) ]
         , p [] [ text (Rdf.beskrivelse graf iri) ]
         , spørreLenke
         ]
            ++ innhold
            ++ (if List.isEmpty klasseskjemaer then
                    []

                else
                    [ Html.section [ Html.Attributes.class "klassedefinisjon" ]
                        (h2 [] [ text "Klassedefinisjon" ]
                            :: Formatvalg.klasse "Format for klassedefinisjonen" velgKlasse format.klasse klasseskjemaer
                        )
                    ]
               )
            ++ Eksempler.view (Rdf.navn graf) velgEksempel format.eksempel eksempler
            ++ [ p [] [ text ("IRI: " ++ iri) ]
               , p []
                    [ a [ href turtleSti ] [ text "Turtle for denne siden" ]
                    , text " · "
                    , a [ href "/ontologi.ttl" ] [ text "Hele ontologien i Turtle" ]
                    ]
               ]
        )
