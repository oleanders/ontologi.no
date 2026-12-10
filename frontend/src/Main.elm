port module Main exposing (main)

import Begrepsside
import Browser
import Eksempler exposing (Eksempel)
import Klasseformater
import Html exposing (Html)
import Html.Lazy
import Modellkart
import Random
import Rdf exposing (Graf, Sidelenke, Utsagn)
import Sparql
import SparqlHefte
import SparqlPort
import SparqlResultat
import Temaoversikt
import Toppfelt


type alias Flagg =
    { iri : String
    , turtleSti : String
    , sider : List Sidelenke
    , utsagn : List Utsagn
    , eksempler : List Eksempel
    , klasseTurtle : Maybe String
    , sparqlKontekst : Maybe String
    , modellkart : Bool
    , forrigeReplikk : Maybe String
    }


type alias ValgteFormater =
    { eksempel : String, klasse : String }


type alias Modell =
    { side : Side, sparql : Sparql.Modell }


type Side
    = Forside Graf (Maybe String)
    | Begrep Begrepsside.Side Graf ValgteFormater
    | Spørreside
    | Kart Graf Modellkart.Modell


type Melding
    = VelgFormat String
    | VelgKlasseformat String
    | GjenopprettFormat ValgteFormater
    | ReplikkTrukket String
    | ÅpneHefte
    | KartMelding Modellkart.Melding
    | SparqlMelding Sparql.Melding
    | SparqlSvar SparqlResultat.Svar


port lagreFormat : String -> Cmd msg


port lagreReplikk : String -> Cmd msg


port lagreKlasseformat : String -> Cmd msg


port lagretFormat : (ValgteFormater -> msg) -> Sub msg


main : Program Flagg Modell Melding
main =
    Browser.element
        { init = init
        , view = view
        , update = update
        , subscriptions = subscriptions
        }


init : Flagg -> ( Modell, Cmd Melding )
init flagg =
    let
        ( side, kommando ) =
            initSide flagg

        sti =
            case flagg.sparqlKontekst of
                Just kontekst ->
                    kontekst

                Nothing ->
                    List.filter (\s -> s.iri == flagg.iri) flagg.sider
                        |> List.head |> Maybe.map .sti |> Maybe.withDefault ""
    in
    ( { side = side, sparql = Sparql.init flagg.sider sti }, kommando )


initSide : Flagg -> ( Side, Cmd Melding )
initSide flagg =
    case flagg.sparqlKontekst of
        Just _ ->
            ( Spørreside, Cmd.none )

        Nothing ->
            let
                graf =
                    Rdf.fraUtsagn flagg.sider flagg.utsagn
            in
            if flagg.modellkart then
                ( Kart graf Modellkart.init, Cmd.none )

            else if String.isEmpty flagg.iri then
                ( Forside graf Nothing
                , Random.generate ReplikkTrukket (Toppfelt.trekkReplikk flagg.forrigeReplikk)
                )

            else
                ( Begrep
                    { iri = flagg.iri
                    , turtleSti = flagg.turtleSti
                    , eksempler = flagg.eksempler
                    , klasseskjemaer =
                        flagg.klasseTurtle
                            |> Maybe.map (Klasseformater.formater graf flagg.iri)
                            |> Maybe.withDefault []
                    }
                    graf
                    { eksempel = "", klasse = "" }
                , Cmd.none
                )


view : Modell -> Html Melding
view modell =
    Html.div []
        [ Html.Lazy.lazy visSide modell.side
        , case modell.side of
            Spørreside ->
                Html.map SparqlMelding (Sparql.view modell.sparql)

            Kart _ _ ->
                Html.text ""

            _ ->
                Html.map SparqlMelding (Html.Lazy.lazy SparqlHefte.view modell.sparql)
        ]


visSide : Side -> Html Melding
visSide sidevisning =
    case sidevisning of
        Forside graf replikk ->
            Html.div [] [ Toppfelt.view (Toppfelt.Stort replikk), Temaoversikt.view ÅpneHefte graf ]

        Begrep side graf format ->
            Html.div [] [ Toppfelt.view Toppfelt.Kompakt, Begrepsside.view ÅpneHefte VelgFormat VelgKlasseformat format graf side ]

        Spørreside ->
            Toppfelt.view Toppfelt.Kompakt

        Kart graf kart ->
            Html.div [] [ Toppfelt.view Toppfelt.Kompakt, Html.map KartMelding (Modellkart.view graf kart) ]


update : Melding -> Modell -> ( Modell, Cmd Melding )
update melding modell =
    case ( melding, modell.side ) of
        ( ReplikkTrukket replikk, Forside graf _ ) ->
            ( { modell | side = Forside graf (Just replikk) }, lagreReplikk replikk )

        ( VelgFormat format, Begrep side graf valgte ) ->
            ( { modell | side = Begrep side graf { valgte | eksempel = format } }, lagreFormat format )

        ( VelgKlasseformat format, Begrep side graf valgte ) ->
            ( { modell | side = Begrep side graf { valgte | klasse = format } }, lagreKlasseformat format )

        ( GjenopprettFormat format, Begrep side graf _ ) ->
            ( { modell | side = Begrep side graf format }, Cmd.none )

        ( KartMelding handling, Kart graf kart ) ->
            ( { modell | side = Kart graf (Modellkart.update handling kart) }, Cmd.none )

        ( ÅpneHefte, _ ) ->
            let
                ( ny, kjør ) =
                    oppdaterSparql Sparql.Kjør modell
            in
            ( ny, Cmd.batch [ SparqlPort.apneHefte (), kjør ] )

        ( SparqlMelding handling, _ ) ->
            oppdaterSparql handling modell

        ( SparqlSvar svar, _ ) ->
            ( { modell | sparql = Sparql.motta svar modell.sparql }, Cmd.none )

        _ ->
            ( modell, Cmd.none )


oppdaterSparql : Sparql.Melding -> Modell -> ( Modell, Cmd Melding )
oppdaterSparql handling modell =
    let
        ( ny, forespørsel ) =
            Sparql.update handling modell.sparql
    in
    ( { modell | sparql = ny }, Maybe.map SparqlPort.kjorSparql forespørsel |> Maybe.withDefault Cmd.none )


subscriptions : Modell -> Sub Melding
subscriptions modell =
    Sub.batch
        [ SparqlPort.mottaSparql (SparqlResultat.les >> SparqlSvar)
        , case modell.side of
            Begrep _ _ _ ->
                lagretFormat GjenopprettFormat

            _ ->
                Sub.none
        ]
