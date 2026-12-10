module Modellkart exposing (Melding, Modell, init, update, view)

import Dict exposing (Dict)
import Html exposing (Html, a, button, details, div, h1, h2, h3, label, li, main_, option, p, section, select, summary, text, ul)
import Html.Attributes as H
import Html.Events exposing (onClick, onInput)
import Rdf exposing (Graf, Kant)
import Svg exposing (Svg)
import Svg.Attributes as S


type alias Modell =
    { vinkel : Float, valgt : String }


type Melding
    = Vri Float
    | Nullstill
    | Velg String


init : Modell
init =
    { vinkel = 0, valgt = "" }


update : Melding -> Modell -> Modell
update melding modell =
    case melding of
        Vri delta ->
            { modell | vinkel = modell.vinkel + delta }

        Nullstill ->
            { modell | vinkel = 0 }

        Velg iri ->
            { modell | valgt = iri }


type alias Node =
    { id : String, navn : String, sti : String }


type alias Punkt =
    { x : Float, y : Float, dybde : Float, skala : Float, halvbredde : Float }


plasser : Float -> Int -> Int -> Node -> Punkt
plasser vinkel antall indeks node =
    let
        rader =
            (antall + 1) // 2

        venstre =
            indeks < rader

        t =
            toFloat (modBy rader indeks) / toFloat (max 1 (rader - 1))

        side =
            if venstre then -1 else 1

        x =
            side * (255 + 62 * sin (pi * t))

        y =
            490 * (t - 0.5)

        z =
            side * 85 * sin (pi * (t - 0.5))

        dybde =
            z * cos vinkel - x * sin vinkel

        skala =
            1030 / (1030 - dybde)
    in
    { x = (x * cos vinkel + z * sin vinkel) * skala
    , y = y * skala
    , dybde = dybde
    , skala = skala
    , halvbredde = max 46 (toFloat (String.length node.navn) * 4.3 + 12)
    }

view : Graf -> Modell -> Html Melding
view graf modell =
    let
        { noder, kanter } =
            Rdf.heltDiagram graf

        sortert =
            List.sortBy .navn noder

        posisjoner =
            List.indexedMap (\i node -> ( node, plasser modell.vinkel (List.length sortert) i node )) sortert

        punkter =
            Dict.fromList (List.map (\( node, punkt ) -> ( node.id, punkt )) posisjoner)

        valgte =
            List.filter (\node -> node.id == modell.valgt) sortert |> List.head

        lenker =
            List.filter (\kant -> kant.fra == modell.valgt || kant.til == modell.valgt) kanter
    in
    main_ [ H.class "modellkart" ]
        [ p [ H.class "seriemerke" ] [ text "Ekstra stort nummer!" ]
        , h1 [] [ text "Modellkart i 3D" ]
        , p [] [ text "Hele modellen i én rute. Vri kartet, eller velg et begrep for å se egenskaper og koblinger." ]
        , div [ H.class "modellkart-verktøy" ]
            [ button [ H.type_ "button", onClick (Vri -0.28) ] [ text "← Vri" ]
            , button [ H.type_ "button", onClick (Vri 0.28) ] [ text "Vri →" ]
            , button [ H.type_ "button", onClick Nullstill ] [ text "Til start" ]
            , label [ H.for "kart-valg" ] [ text "Begrep" ]
            , select [ H.id "kart-valg", onInput Velg ]
                (option [ H.value "", H.selected (String.isEmpty modell.valgt) ] [ text "Alle begreper" ]
                    :: List.map (\node -> option [ H.value node.id, H.selected (node.id == modell.valgt) ] [ text node.navn ]) sortert
                )
            ]
        , p [ H.class "modellkart-mobilhint" ] [ text "Sveip sideveis for å se hele kartet." ]
        , div [ H.class "modellkart-ramme", H.tabindex 0, H.attribute "role" "region", H.attribute "aria-label" "Rullbart modellkart" ]
            [ Svg.svg [ S.viewBox "-475 -360 950 720", S.width "950", S.height "720", H.attribute "aria-label" "Tredimensjonalt modellkart" ]
                (Svg.title [] [ Svg.text "Alle klasser og relasjoner" ]
                    :: pilspiss
                    :: (List.indexedMap (tegnKant punkter modell.valgt) kanter
                            ++ List.map (tegnNode modell.valgt) (List.sortBy (Tuple.second >> .dybde) posisjoner)
                       )
                )
            ]
        , p [ H.class "modellkart-forklaring" ]
            [ text (String.fromInt (List.length noder) ++ " begreper · " ++ String.fromInt (List.length kanter) ++ " piler · stiplet betyr «er en type».") ]
        , case valgte of
            Just node ->
                detaljer graf node lenker

            Nothing ->
                p [] [ text "Velg et begrep i kartet eller lista for å se egenskapene." ]
        , details [ H.class "modellkart-liste" ]
            [ summary [] [ text "Alle relasjoner som tekst" ]
            , ul [] (List.map (relasjon graf) kanter)
            ]
        ]


pilspiss : Svg msg
pilspiss =
    Svg.defs []
        [ Svg.marker [ S.id "modellkart-pil", S.viewBox "0 0 10 10", S.refX "9", S.refY "5", S.markerWidth "7", S.markerHeight "7", S.orient "auto" ]
            [ Svg.path [ S.d "M 0 0 L 10 5 L 0 10 Z", S.fill "#191716" ] [] ]
        ]


tegnKant : Dict String Punkt -> String -> Int -> Kant -> Svg msg
tegnKant punkter valgt indeks kant =
    let
        punkt x y =
            String.fromFloat x ++ " " ++ String.fromFloat y

        bane fra til =
            if kant.fra == kant.til then
                "M " ++ punkt (fra.x - 22) (fra.y - 13)
                    ++ " C " ++ punkt (fra.x - 57) (fra.y - 83)
                    ++ " " ++ punkt (fra.x + 57) (fra.y - 83)
                    ++ " " ++ punkt (fra.x + 22) (fra.y - 15)

            else
                let
                    dx =
                        til.x - fra.x

                    dy =
                        til.y - fra.y

                    sving =
                        toFloat (modBy 5 indeks - 2) * 0.065

                    cx =
                        if fra.x * til.x > 0 then
                            (fra.x + til.x) / 2 * (0.72 - 0.075 * toFloat (modBy 5 indeks))

                        else
                            (fra.x + til.x) / 2 - dy * sving

                    cy =
                        (fra.y + til.y) / 2 + dx * sving

                    kantpunkt node =
                        let
                            x =
                                cx - node.x

                            y =
                                cy - node.y

                            stopp =
                                1 / max 1 (max (abs x / ((node.halvbredde + 2) * node.skala)) (abs y / (18 * node.skala)))
                        in
                        punkt (node.x + x * stopp) (node.y + y * stopp)
                in
                "M " ++ kantpunkt fra ++ " Q " ++ punkt cx cy ++ " " ++ kantpunkt til
    in
    case ( Dict.get kant.fra punkter, Dict.get kant.til punkter ) of
        ( Just fra, Just til ) ->
            Svg.path
                [ S.d (bane fra til)
                , S.class
                    (if valgt == "" || kant.fra == valgt || kant.til == valgt then
                        "modellkart-kant"

                     else
                        "modellkart-kant modellkart-dempet"
                    )
                , S.strokeDasharray (if kant.navn == "er en type" then "7 5" else "none")
                , S.markerEnd "url(#modellkart-pil)"
                ]
                [ Svg.title [] [ Svg.text kant.navn ] ]

        _ ->
            Svg.g [] []


tegnNode : String -> ( Node, Punkt ) -> Svg Melding
tegnNode valgt ( node, punkt ) =
    Svg.g
        [ S.class (if node.id == valgt then "modellkart-node modellkart-valgt" else "modellkart-node")
        , S.transform ("translate(" ++ String.fromFloat punkt.x ++ " " ++ String.fromFloat punkt.y ++ ") scale(" ++ String.fromFloat punkt.skala ++ ")")
        , onClick (Velg node.id)
        ]
        [ Svg.rect [ S.x (String.fromFloat (-punkt.halvbredde)), S.y "-16", S.width (String.fromFloat (2 * punkt.halvbredde)), S.height "32" ] []
        , Svg.text_ [ S.y "5", S.textAnchor "middle" ] [ Svg.text node.navn ]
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
        , h3 [] [ text "Relasjoner i kartet" ]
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
