module Modellkart exposing (Melding, Modell, init, update, view)

import Dict
import Html exposing (Html, a, details, div, h1, h2, h3, input, label, li, main_, option, p, section, select, summary, text, ul)
import Html.Attributes as H
import Html.Events exposing (on, onCheck, onInput)
import Json.Decode as D
import Json.Encode as E
import Rdf exposing (Graf, Kant)
import Set


type alias Modell =
    { valgt : String, visArv : Bool, visTema : Bool }


type Melding
    = Velg String
    | VisArv Bool
    | VisTema Bool


init : Modell
init =
    { valgt = "", visArv = True, visTema = True }


update : Melding -> Modell -> Modell
update melding modell =
    case melding of
        Velg iri ->
            { modell | valgt = iri }

        VisArv vis ->
            { modell | visArv = vis }

        VisTema vis ->
            { modell | visTema = vis }


type alias Node =
    { id : String, navn : String, sti : String }


view : Graf -> Modell -> Html Melding
view graf modell =
    let
        { noder, kanter } =
            Rdf.heltDiagram graf

        sortert =
            List.sortBy .navn noder

        temaer =
            Rdf.emneRot graf
                |> List.map
                    (\iri ->
                        { navn = Rdf.navn graf iri
                        , medlemmer =
                            Rdf.alleVia
                                (\id ->
                                    if Dict.get id graf.sider |> Maybe.map .erEmne |> Maybe.withDefault False then
                                        Rdf.emneBarn graf id

                                    else
                                        []
                                )
                                iri
                        }
                    )

        valgte =
            List.filter (\node -> node.id == modell.valgt) sortert |> List.head

        synligeKanter =
            List.filter (\kant -> modell.visArv || not kant.arv) kanter

        lenker =
            List.filter (\kant -> kant.fra == modell.valgt || kant.til == modell.valgt) synligeKanter
    in
    main_ [ H.class "modellkart" ]
        [ p [ H.class "seriemerke" ] [ text "Ekstra stort nummer!" ]
        , h1 [] [ text "Modellkart i 3D" ]
        , p [] [ text "Dra for å rotere. Bruk rullehjulet eller klyp for å zoome. Velg et begrep for å se egenskaper og koblinger." ]
        , div [ H.class "modellkart-verktøy" ]
            [ label [ H.for "kart-valg" ] [ text "Begrep" ]
            , select [ H.id "kart-valg", onInput Velg ]
                (option [ H.value "", H.selected (String.isEmpty modell.valgt) ] [ text "Alle begreper" ]
                    :: List.map (\node -> option [ H.value node.id, H.selected (node.id == modell.valgt) ] [ text node.navn ]) sortert
                )
            , label [ H.class "modellkart-arv" ]
                [ input [ H.type_ "checkbox", H.checked modell.visArv, onCheck VisArv ] []
                , text "Vis arv"
                ]
            , label [ H.class "modellkart-arv" ]
                [ input [ H.type_ "checkbox", H.checked modell.visTema, onCheck VisTema ] []
                , text "Vis tema"
                ]
            , if String.isEmpty modell.valgt then
                text ""

              else
                a [ H.href "#kart-detaljer" ] [ text "Til egenskaper ↓" ]
            ]
        , Html.node "modellkart-3d"
            [ H.class "modellkart-ramme"
            , H.attribute "role" "region"
            , H.attribute "aria-label" "Roterbart 3D-kart"
            , H.attribute "valgt" modell.valgt
            , H.attribute "vis-arv" (if modell.visArv then
                "ja"

              else
                "nei"
              )
            , H.attribute "vis-tema" (if modell.visTema then
                "ja"

              else
                "nei"
              )
            , H.property "grafdata" (grafdata sortert kanter temaer)
            , on "begrep-valgt" (D.field "detail" D.string |> D.map Velg)
            ]
            []
        , p [ H.class "modellkart-forklaring" ]
            [ text (String.fromInt (List.length noder) ++ " begreper · " ++ String.fromInt (List.length synligeKanter) ++ " piler")
            , Html.span [ H.class "modellkart-nøkkel" ] [ text "Relasjon" ]
            , Html.span [ H.class "modellkart-nøkkel arv" ] [ text "Arv (er en type)" ]
            ]
        , if modell.visTema then
            p [ H.class "modellkart-temaer" ]
                (List.indexedMap
                    (\i tema ->
                        Html.span [ H.class "modellkart-tema", H.attribute "data-temafarge" (String.fromInt (modBy 4 i)) ]
                            [ text tema.navn ]
                    )
                    temaer
                )

          else
            text ""
        , case valgte of
            Just node ->
                detaljer graf node lenker

            Nothing ->
                p [] [ text "Velg et begrep i kartet eller lista for å se egenskapene." ]
        , details [ H.class "modellkart-liste" ]
            [ summary [] [ text "Koblinger som tekst" ]
            , ul [] (List.map (relasjon graf) synligeKanter)
            ]
        ]


grafdata : List Node -> List Kant -> List { navn : String, medlemmer : Set.Set String } -> E.Value
grafdata noder kanter temaer =
    E.object
        [ ( "nodes", E.list (\node -> E.object [ ( "id", E.string node.id ), ( "navn", E.string node.navn ) ]) noder )
        , ( "temaer"
          , E.list
                (\tema ->
                    E.object
                        [ ( "navn", E.string tema.navn )
                        , ( "medlemmer", E.list E.string (Set.toList tema.medlemmer) )
                        ]
                )
                temaer
          )
        , ( "links"
          , E.list
                (\kant ->
                    E.object
                        [ ( "source", E.string kant.fra )
                        , ( "target", E.string kant.til )
                        , ( "navn", E.string kant.navn )
                        , ( "arv", E.bool kant.arv )
                        ]
                )
                kanter
          )
        ]


detaljer : Graf -> Node -> List Kant -> Html Melding
detaljer graf node kanter =
    let
        egenskaper navn irier =
            if List.isEmpty irier then
                text ""

            else
                div []
                    [ h3 [] [ text navn ]
                    , ul []
                        (irier
                            |> List.sortBy (Rdf.navn graf)
                            |> List.map (\iri -> li [] [ text (Rdf.navn graf iri), typer graf iri ])
                        )
                    ]
    in
    section [ H.class "modellkart-liste", H.id "kart-detaljer" ]
        [ h2 [] [ a [ H.href node.sti ] [ text node.navn ] ]
        , p [] [ text (Rdf.beskrivelse graf node.id) ]
        , egenskaper "Egne egenskaper" (Rdf.direkteEgenskaper graf node.id)
        , egenskaper "Arvede egenskaper" (Rdf.arvedeEgenskaper graf node.id)
        , h3 [] [ text "Koblinger i kartet" ]
        , if List.isEmpty kanter then
            p [] [ text "Ingen piler til eller fra dette begrepet." ]

          else
            ul [] (List.map (relasjon graf) kanter)
        ]


typer : Graf -> String -> Html msg
typer graf iri =
    let
        navn id =
            if String.startsWith Rdf.xsd id then
                "xsd:" ++ String.dropLeft (String.length Rdf.xsd) id

            else
                Rdf.navn graf id
    in
    case Rdf.verdityper graf iri of
        [] ->
            text ""

        verdier ->
            text (" · " ++ String.join ", " (List.map navn verdier))


relasjon : Graf -> Kant -> Html msg
relasjon graf kant =
    let
        lenke iri =
            case Dict.get iri graf.sider of
                Just side ->
                    a [ H.href side.sti ] [ text (Rdf.navn graf iri) ]

                Nothing ->
                    text (Rdf.navn graf iri)
    in
    li [] [ lenke kant.fra, text (" → " ++ kant.navn ++ " → "), lenke kant.til ]
