module Begrepsside exposing (Side, view)

import Diagram
import Dict
import Eksempler exposing (Eksempel)
import Formatvalg exposing (Format)
import Html exposing (Html, a, code, h1, h2, main_, p, text, ul)
import Html.Attributes exposing (href)
import Meny
import Rdf exposing (Graf)
import SparqlHefte


type alias Side =
    { iri : String
    , turtleSti : String
    , modellSti : String
    , forside : String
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


view : msg -> (String -> msg) -> (String -> msg) -> { eksempel : String, klasse : String } -> Graf -> Side -> Html msg
view åpne velgEksempel velgKlasse format graf { iri, turtleSti, modellSti, forside, eksempler, klasseskjemaer } =
    let
        erEmne =
            Dict.get iri graf.sider |> Maybe.map .erEmne |> Maybe.withDefault False

        turtleLenke sti filnavn tekst =
            if String.startsWith "blob:" sti then
                a [ href sti, Html.Attributes.download filnavn ] [ text tekst ]

            else
                a [ href sti ] [ text tekst ]

        klasserelasjon tittel klasser =
            if List.isEmpty klasser then
                []

            else
                let
                    lenker =
                        List.sortBy (Rdf.navn graf) klasser
                            |> List.map (lenke graf)
                            |> List.intersperse (text ", ")
                in
                [ p [] (text (tittel ++ ": ") :: lenker) ]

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
                , ul [] (Meny.underemner graf iri)
                , h2 [] [ text "Diagram" ]
                , p [] [ text "Begreper i temaet og underemnene, med relasjoner og nærmeste naboer." ]
                , Diagram.view noder kanter
                ]

            else
                klasserelasjon "Underklasse av" (Rdf.overklasser graf iri)
                    ++ klasserelasjon "Har underklasser" (Rdf.underklasser graf iri)
                    ++ egenskaper "Egenskaper" (Rdf.direkteEgenskaper graf iri)
                    ++ egenskaper "Arvede egenskaper" (Rdf.arvedeEgenskaper graf iri)

    in
    main_ []
        ([ Meny.view åpne forside graf iri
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
         , SparqlHefte.åpner åpne "SPARQL for denne siden"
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
                    [ turtleLenke turtleSti "utdrag.ttl" "Turtle for denne siden"
                    , text " · "
                    , turtleLenke modellSti "modell.ttl" "Hele ontologien i Turtle"
                    ]
               ]
        )
