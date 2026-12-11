module Diagram exposing (view)

import Dict
import Html exposing (Html)
import Html.Attributes as H
import Svg exposing (Svg)
import Svg.Attributes as A


type alias Begrep =
    { id : String, navn : String, sti : String }


type alias Relasjon a =
    { a | fra : String, til : String, navn : String }


type alias Punkt =
    ( Float, Float )


view : List Begrep -> List (Relasjon a) -> Html msg
view begreper relasjoner =
    if List.isEmpty begreper then
        Html.p [] [ Html.text "Ingen begreper å vise i diagrammet ennå." ]

    else
        let
            boksbredde =
                30 + 8 * toFloat (List.maximum (List.map (.navn >> String.length) begreper) |> Maybe.withDefault 0)

            antall =
                List.length begreper

            ( bredde, hoyde ) =
                if antall == 1 then
                    ( boksbredde + 100, 200 )

                else if antall == 2 then
                    let
                        lengsteEtikett =
                            List.maximum (List.map (.navn >> String.length) relasjoner) |> Maybe.withDefault 0
                    in
                    ( 2 * boksbredde + 72 + max 100 (46 + 8 * toFloat lengsteEtikett), 160 )

                else
                    ( max 640 (toFloat antall * boksbredde / 1.5 + 80)
                    , max 385 (toFloat antall * 52)
                    )

            plasseringer =
                List.indexedMap
                    (\i begrep -> ( begrep, plasser bredde hoyde boksbredde antall i ))
                    begreper

            oppslag =
                Dict.fromList (List.map (\( begrep, sted ) -> ( begrep.id, ( begrep, sted ) )) plasseringer)

            kant { fra, til, navn } =
                Maybe.map2
                    (\( kilde, start ) ( maal, slutt ) ->
                        ( ( min fra til, max fra til ), ( navn, kilde, maal ), ( start, slutt ) )
                    )
                    (Dict.get fra oppslag)
                    (Dict.get til oppslag)

            kanter =
                List.filterMap kant relasjoner

            parallelle =
                List.foldr
                    (\( par, innhold, punkter ) ->
                        Dict.update par (\verdi -> Just (( innhold, punkter ) :: Maybe.withDefault [] verdi))
                    )
                    Dict.empty
                    kanter

            tegnKant indeks antallKanter ( ( navn, _, _ ), ( start, slutt ) ) =
                tegnPil (antall <= 2 && antallKanter == 1) boksbredde (toFloat indeks - toFloat (antallKanter - 1) / 2) navn start slutt

            piler =
                Dict.values parallelle
                    |> List.concatMap (\gruppe -> List.indexedMap (\i -> tegnKant i (List.length gruppe)) gruppe)

            tekstlinje ( _, ( navn, kilde, maal ), _ ) =
                Html.li []
                    [ Html.a [ H.href kilde.sti ] [ Html.text kilde.navn ]
                    , Html.text (" → " ++ navn ++ " → ")
                    , Html.a [ H.href maal.sti ] [ Html.text maal.navn ]
                    ]
        in
        Html.div []
            [ Html.div
                [ H.classList [ ( "begrepsdiagram", True ), ( "begrepsdiagram-par", antall == 2 ) ]
                , H.tabindex 0
                , H.attribute "role" "region"
                , H.attribute "aria-label" "Begrepsdiagram"
                ]
                [ Svg.svg
                    [ A.viewBox ("0 0 " ++ tall bredde ++ " " ++ tall hoyde)
                    , A.width (tall bredde)
                    , A.height (tall hoyde)
                    , A.fontFamily "system-ui, sans-serif"
                    ]
                    (Svg.title [] [ Svg.text "Begreper og rettede relasjoner" ]
                        :: pilspiss
                        :: (piler ++ List.map (tegnBegrep boksbredde) plasseringer)
                    )
                ]
            , if List.isEmpty kanter then
                Html.p [] [ Html.text "Ingen relasjoner mellom begrepene i diagrammet." ]

              else
                Html.details []
                    [ Html.summary [] [ Html.text "Relasjoner i tekst" ]
                    , Html.ul [] (List.map tekstlinje kanter)
                    ]
            ]


plasser : Float -> Float -> Float -> Int -> Int -> Punkt
plasser bredde hoyde boksbredde antall i =
    if antall == 1 then
        ( bredde / 2, hoyde * 0.55 )

    else if antall == 2 then
        let
            marg =
                boksbredde / 2 + 36
        in
        ( if i == 0 then
            marg

          else
            bredde - marg
        , hoyde * 0.55
        )

    else
        let
            vinkel =
                2 * pi * toFloat i / toFloat antall - pi / 2
        in
        ( bredde / 2 + cos vinkel * (bredde / 2 - boksbredde / 2 - 26)
        , hoyde / 2 + sin vinkel * (hoyde / 2 - 80)
        )


tegnBegrep : Float -> ( Begrep, Punkt ) -> Svg msg
tegnBegrep bredde ( begrep, ( x, y ) ) =
    Svg.a
        [ A.class "diagram-node"
        , H.attribute "href" begrep.sti
        , A.xlinkHref begrep.sti
        , H.attribute "aria-label" begrep.navn
        , H.tabindex 0
        ]
        [ Svg.rect
            [ A.x (tall (x - bredde / 2))
            , A.y (tall (y - 20))
            , A.width (tall bredde)
            , A.height "40"
            , A.rx "1"
            ]
            []
        , Svg.text_
            [ A.x (tall x)
            , A.y (tall (y + 5))
            , A.textAnchor "middle"
            , A.fill "#191716"
            , A.fontWeight "700"
            , A.fontSize "14"
            ]
            [ Svg.text begrep.navn ]
        ]


pilspiss : Svg msg
pilspiss =
    Svg.defs []
        [ Svg.marker
            [ A.id "tema-pilspiss"
            , A.viewBox "0 0 10 10"
            , A.refX "9"
            , A.refY "5"
            , A.markerWidth "7"
            , A.markerHeight "7"
            , A.orient "auto"
            ]
            [ Svg.path [ A.d "M 0 0 L 10 5 L 0 10 Z", A.fill "#191716" ] [] ]
        ]


tegnPil : Bool -> Float -> Float -> String -> Punkt -> Punkt -> Svg msg
tegnPil visBoble boksbredde parallell navn ( ( x1, y1 ) as fra ) ( ( x2, y2 ) as til ) =
    let
        ( bane, ( etikettX, etikettY ) ) =
            if fra == til then
                let
                    hoyde =
                        64 + parallell * 20

                    topp =
                        y1 - hoyde
                in
                ( "M " ++ punkt ( x1 - 14, y1 - 20 )
                    ++ " C " ++ punkt ( x1 - 52, topp ) ++ " " ++ punkt ( x1 + 52, topp ) ++ " " ++ punkt ( x1 + 14, y1 - 20 )
                , ( x1, y1 - 18 - 0.75 * (hoyde - 20) )
                )

            else
                let
                    dx =
                        x2 - x1

                    dy =
                        y2 - y1

                    lengde =
                        sqrt (dx * dx + dy * dy)

                    retning =
                        if fra < til then
                            1

                        else
                            -1

                    boy =
                        parallell * 64 * retning

                    ( cx, cy ) =
                        ( (x1 + x2) / 2 - dy * boy / lengde
                        , (y1 + y2) / 2 + dx * boy / lengde
                        )

                    start =
                        bokskant boksbredde fra ( cx, cy )

                    slutt =
                        bokskant boksbredde til ( cx, cy )
                in
                ( "M " ++ punkt start ++ " Q " ++ punkt ( cx, cy ) ++ " " ++ punkt slutt
                , ( (Tuple.first start + 2 * cx + Tuple.first slutt) / 4
                  , (Tuple.second start + 2 * cy + Tuple.second slutt) / 4
                  )
                )

        boble =
            if visBoble then
                let
                    halvBredde =
                        11 + 4 * toFloat (String.length navn)

                    venstre =
                        etikettX - halvBredde

                    hoyre =
                        etikettX + halvBredde

                    topp =
                        etikettY - 27

                    bunn =
                        etikettY - 4
                in
                [ Svg.path
                    [ A.class "diagram-boble"
                    , A.d
                        ("M " ++ punkt ( venstre, topp )
                            ++ " H " ++ tall hoyre
                            ++ " V " ++ tall bunn
                            ++ " H " ++ tall (etikettX + 6)
                            ++ " L " ++ punkt ( etikettX - 1, bunn + 7 )
                            ++ " V " ++ tall bunn
                            ++ " H " ++ tall venstre ++ " Z"
                        )
                    ]
                    []
                ]

            else
                []
    in
    Svg.g [ H.attribute "aria-hidden" "true" ]
        ([ Svg.path
            [ A.d bane
            , A.fill "none"
            , A.stroke "#191716"
            , A.strokeWidth "2.2"
            , A.markerEnd "url(#tema-pilspiss)"
            ]
            []
         ]
            ++ boble
            ++ [ Svg.text_
                    [ A.class "diagram-etikett"
                    , A.x (tall etikettX)
                    , A.y (tall (etikettY - 10))
                    , A.textAnchor "middle"
                    ]
                    [ Svg.text navn ]
               ]
        )


bokskant : Float -> Punkt -> Punkt -> Punkt
bokskant bredde ( x, y ) ( motX, motY ) =
    let
        dx =
            motX - x

        dy =
            motY - y

        skala =
            1 / max (abs dx / (bredde / 2 + 2)) (abs dy / 22)
    in
    ( x + dx * skala, y + dy * skala )


punkt : Punkt -> String
punkt ( x, y ) =
    tall x ++ " " ++ tall y


tall : Float -> String
tall verdi =
    String.fromFloat (toFloat (round (verdi * 10)) / 10)
