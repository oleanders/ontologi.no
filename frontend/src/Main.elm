port module Main exposing (main)

import Begrepsside
import Browser
import Eksempler exposing (Eksempel)
import Klasseformater
import Html exposing (Html)
import Random
import Rdf exposing (Graf, Sidelenke, Utsagn)
import Sparql
import SparqlPort
import SparqlResultat
import Toppfelt


type alias Flagg =
    { iri : String
    , turtleSti : String
    , sider : List Sidelenke
    , utsagn : List Utsagn
    , eksempler : List Eksempel
    , klasseTurtle : Maybe String
    , sparqlKontekst : Maybe String
    , forrigeReplikk : Maybe String
    }


type alias ValgteFormater =
    { eksempel : String, klasse : String }


type Modell
    = Forside Graf (Maybe String)
    | Begrep Begrepsside.Side Graf ValgteFormater
    | Spørring Sparql.Modell


type Melding
    = VelgFormat String
    | VelgKlasseformat String
    | GjenopprettFormat ValgteFormater
    | ReplikkTrukket String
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
    case flagg.sparqlKontekst of
        Just sti ->
            ( Spørring (Sparql.init flagg.sider sti), Cmd.none )

        Nothing ->
            let
                graf =
                    Rdf.fraUtsagn flagg.sider flagg.utsagn
            in
            if String.isEmpty flagg.iri then
                ( Forside graf Nothing
                , Random.generate ReplikkTrukket (Toppfelt.trekkReplikk flagg.forrigeReplikk)
                )

            else
                ( Begrep
                    { iri = flagg.iri
                    , turtleSti = flagg.turtleSti
                    , sider = flagg.sider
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
    case modell of
        Forside graf replikk ->
            Html.div [] [ Toppfelt.view (Toppfelt.Stort replikk), Begrepsside.forside graf ]

        Begrep side graf format ->
            Html.div [] [ Toppfelt.view Toppfelt.Kompakt, Begrepsside.view VelgFormat VelgKlasseformat format graf side ]

        Spørring sparql ->
            Html.div [] [ Toppfelt.view Toppfelt.Kompakt, Html.map SparqlMelding (Sparql.view sparql) ]


update : Melding -> Modell -> ( Modell, Cmd Melding )
update melding modell =
    case ( melding, modell ) of
        ( ReplikkTrukket replikk, Forside graf _ ) ->
            ( Forside graf (Just replikk), lagreReplikk replikk )

        ( VelgFormat format, Begrep side graf valgte ) ->
            ( Begrep side graf { valgte | eksempel = format }, lagreFormat format )

        ( VelgKlasseformat format, Begrep side graf valgte ) ->
            ( Begrep side graf { valgte | klasse = format }, lagreKlasseformat format )

        ( GjenopprettFormat format, Begrep side graf _ ) ->
            ( Begrep side graf format, Cmd.none )

        ( SparqlMelding handling, Spørring sparql ) ->
            let
                ( ny, forespørsel ) =
                    Sparql.update handling sparql
            in
            ( Spørring ny, Maybe.map SparqlPort.kjorSparql forespørsel |> Maybe.withDefault Cmd.none )

        ( SparqlSvar svar, Spørring sparql ) ->
            ( Spørring (Sparql.motta svar sparql), Cmd.none )

        _ ->
            ( modell, Cmd.none )


subscriptions : Modell -> Sub Melding
subscriptions modell =
    case modell of
        Spørring _ ->
            SparqlPort.mottaSparql (SparqlResultat.les >> SparqlSvar)

        Begrep _ _ _ ->
            lagretFormat GjenopprettFormat

        Forside _ _ ->
            Sub.none
