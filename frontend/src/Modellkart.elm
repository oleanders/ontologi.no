module Modellkart exposing (Melding, Modell, init, update, view)

import Dict
import Html exposing (Html, a, button, details, div, h1, h2, h3, input, label, li, main_, p, section, summary, text, ul)
import Html.Attributes as H
import Html.Events exposing (on, onCheck, onClick, preventDefaultOn)
import Json.Decode as D
import Json.Encode as E
import Rdf exposing (Graf, Kant)
import Set


type alias Modell =
    { valgt : String
    , visArv : Bool
    , visRelasjoner : Bool
    , visTema : Bool
    , skjulteTemaer : Set.Set String
    , bareDirekte : Bool
    , utsnitt : Int
    }


type Melding
    = Velg String
    | VeksleArv
    | VeksleRelasjoner
    | VisTema Bool
    | Temafilter (Set.Set String) String
    | VisBareDirekte Bool
    | TilpassUtsnitt


init : Modell
init =
    { valgt = "", visArv = True, visRelasjoner = True, visTema = True, skjulteTemaer = Set.empty, bareDirekte = False, utsnitt = 0 }


update : Melding -> Modell -> Modell
update melding modell =
    case melding of
        Velg iri ->
            { modell | valgt = iri, bareDirekte = modell.bareDirekte && iri /= "" }

        VeksleArv ->
            { modell | visArv = not modell.visArv }

        VeksleRelasjoner ->
            { modell | visRelasjoner = not modell.visRelasjoner }

        VisTema vis ->
            { modell | visTema = vis }

        Temafilter skjulte valgt ->
            { modell | skjulteTemaer = skjulte, valgt = valgt, bareDirekte = modell.bareDirekte && valgt /= "" }

        VisBareDirekte vis ->
            { modell | bareDirekte = vis }

        TilpassUtsnitt ->
            { modell | utsnitt = modell.utsnitt + 1 }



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
                        { id = iri
                        , navn = Rdf.navn graf iri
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

        vises skjulte id =
            case List.filter (\tema -> Set.member id tema.medlemmer) temaer of
                [] ->
                    True

                tilhørighet ->
                    List.any (\tema -> not (Set.member tema.id skjulte)) tilhørighet

        temanoder =
            List.filter (.id >> vises modell.skjulteTemaer) sortert

        temaIder =
            Set.fromList (List.map .id temanoder)

        temaknapp i tema =
            let
                aktiv =
                    not (Set.member tema.id modell.skjulteTemaer)

                skjulte =
                    if aktiv then
                        Set.insert tema.id modell.skjulteTemaer

                    else
                        Set.remove tema.id modell.skjulteTemaer

                valgt =
                    if vises skjulte modell.valgt then
                        modell.valgt

                    else
                        ""
            in
            filterknapp "modellkart-tema" aktiv (Temafilter skjulte valgt)
                [ H.attribute "data-temafarge" (String.fromInt (modBy 4 i)) ]
                tema.navn

        valgte =
            List.filter (\node -> node.id == modell.valgt) sortert |> List.head

        filtrerteKanter =
            List.filter
                (\kant ->
                    Set.member kant.fra temaIder
                        && Set.member kant.til temaIder
                        && (if kant.arv then
                                modell.visArv

                            else
                                modell.visRelasjoner
                           )
                )
                kanter

        lenker =
            List.filter (\kant -> kant.fra == modell.valgt || kant.til == modell.valgt) filtrerteKanter

        ( nodeIder, synligeKanter, fokus ) =
            if modell.bareDirekte then
                ( List.foldl (\kant -> Set.insert kant.fra >> Set.insert kant.til) (Set.singleton modell.valgt) lenker
                , lenker
                , modell.valgt
                )

            else
                ( temaIder, filtrerteKanter, "" )
    in
    main_ [ H.class "modellkart" ]
        [ p [ H.class "seriemerke" ] [ text "Ekstra stort nummer!" ]
        , h1 [] [ text "Modellkart" ]
        , p [] [ text "Dra for å rotere. Bruk rullehjulet eller klyp for å zoome. Velg et begrep i kartet for å se egenskaper og koblinger." ]
        , div [ H.class "modellkart-verktøy" ]
            [ button [ H.type_ "button", H.disabled (Set.isEmpty nodeIder), onClick TilpassUtsnitt ] [ text "Tilpass utsnitt" ]
            , label [ H.class "modellkart-avkryssing" ]
                [ input [ H.type_ "checkbox", H.checked modell.visTema, onCheck VisTema ] []
                , text "Vis temaskyer"
                ]
            , if String.isEmpty modell.valgt then
                text ""

              else
                div [ H.class "modellkart-utvalg" ]
                    [ label [ H.class "modellkart-avkryssing" ]
                        [ input [ H.type_ "checkbox", H.checked modell.bareDirekte, onCheck VisBareDirekte ] []
                        , text "Vis bare direkte koblinger"
                        ]
                    , a [ H.href "#kart-detaljer" ] [ text "Til egenskaper ↓" ]
                    ]
            ]
        , Html.node "modellkart-3d"
            [ H.class "modellkart-ramme"
            , H.attribute "role" "region"
            , H.attribute "aria-label" "Roterbart 3D-kart. Velg begrep med venstre og høyre piltast. Fjern valget med Escape."
            , H.tabindex 0
            , tastaturvalg (List.filter (\node -> Set.member node.id nodeIder) temanoder) modell.valgt
            , H.attribute "valgt" modell.valgt
            , H.attribute "utsnitt" (String.fromInt modell.utsnitt)
            , H.attribute "kartfilter"
                (E.encode 0
                    (E.object
                        [ ( "noder", E.list E.string (Set.toList nodeIder) )
                        , ( "fokus", E.string fokus )
                        , ( "skjulteTemaer", E.list E.string (Set.toList modell.skjulteTemaer) )
                        , ( "visArv", E.bool modell.visArv )
                        , ( "visRelasjoner", E.bool modell.visRelasjoner )
                        , ( "visTema", E.bool modell.visTema )
                        ]
                    )
                )
            , H.property "grafdata" (grafdata sortert kanter temaer)
            , on "begrep-valgt" (D.field "detail" D.string |> D.map Velg)
            ]
            []
        , div [ H.class "modellkart-forklaring" ]
            [ Html.span [ H.attribute "aria-live" "polite" ]
                [ text (Maybe.map (\node -> node.navn ++ " · ") valgte |> Maybe.withDefault "")
                , text (antall (Set.size nodeIder) "begrep" "begreper" ++ " · " ++ antall (List.length synligeKanter) "pil" "piler") ]
            , filterknapp "modellkart-nøkkel" modell.visRelasjoner VeksleRelasjoner [] "Relasjon"
            , filterknapp "modellkart-nøkkel arv" modell.visArv VeksleArv [] "Arv (er en type)"
            ]
        , div [ H.class "modellkart-temaer" ] (List.indexedMap temaknapp temaer)
        , case valgte of
            Just node ->
                detaljer graf node lenker

            Nothing ->
                if Set.isEmpty nodeIder then
                    p [] [ text "Ingen synlige begreper. Slå på et tema for å vise begrepene i kartet." ]

                else
                    text ""
        , details [ H.class "modellkart-liste" ]
            [ summary [] [ text "Koblinger som tekst" ]
            , if List.isEmpty synligeKanter then
                p [] [ text "Ingen synlige koblinger med disse filtrene." ]

              else
                ul [] (List.map (relasjon graf) synligeKanter)
            ]
        ]


tastaturvalg : List Node -> String -> Html.Attribute Melding
tastaturvalg noder valgt =
    let
        neste rekkefølge =
            case rekkefølge of
                [] ->
                    D.fail "Ingen synlige begreper"

                første :: _ ->
                    D.succeed ( Velg (etterValgt rekkefølge første.id), True )

        etterValgt liste første =
            case liste of
                a :: b :: resten ->
                    if a.id == valgt then
                        b.id

                    else
                        etterValgt (b :: resten) første

                _ ->
                    første

        tast t =
            case t of
                "ArrowRight" ->
                    neste noder

                "ArrowLeft" ->
                    neste (List.reverse noder)

                "Escape" ->
                    D.succeed ( Velg "", True )

                _ ->
                    D.fail "Annen tast"
    in
    preventDefaultOn "keydown"
        (D.map3 (\alt ctrl meta -> alt || ctrl || meta)
            (D.field "altKey" D.bool)
            (D.field "ctrlKey" D.bool)
            (D.field "metaKey" D.bool)
            |> D.andThen
                (\snarvei ->
                    if snarvei then
                        D.fail "Nettlesersnarvei"

                    else
                        D.field "key" D.string |> D.andThen tast
                )
        )


antall : Int -> String -> String -> String
antall n entall flertall =
    String.fromInt n
        ++ " "
        ++ (if n == 1 then
                entall

            else
                flertall
           )


filterknapp : String -> Bool -> Melding -> List (Html.Attribute Melding) -> String -> Html Melding
filterknapp klasse aktiv melding attributter navn =
    button
        ([ H.type_ "button", H.class ("modellkart-filter " ++ klasse), H.attribute "aria-pressed" (if aktiv then "true" else "false"), onClick melding ] ++ attributter)
        [ text navn ]


grafdata : List Node -> List Kant -> List { id : String, navn : String, medlemmer : Set.Set String } -> E.Value
grafdata noder kanter temaer =
    E.object
        [ ( "nodes", E.list (\node -> E.object [ ( "id", E.string node.id ), ( "navn", E.string node.navn ) ]) noder )
        , ( "temaer"
          , E.list
                (\tema ->
                    E.object
                        [ ( "id", E.string tema.id )
                        , ( "navn", E.string tema.navn )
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
