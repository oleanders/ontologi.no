port module Main exposing (main)

import Begrepsside
import Browser
import Eksempler exposing (Eksempel)
import Formatvalg exposing (Format)
import Html exposing (Html)
import Rdf exposing (Graf, Sidelenke, Utsagn)
import Sparql
import SparqlPort


type alias Flagg =
    { iri : String
    , turtleSti : String
    , sider : List Sidelenke
    , utsagn : List Utsagn
    , eksempler : List Eksempel
    , klasseskjemaer : List Format
    , sparqlKontekst : Maybe String
    }


type alias ValgteFormater =
    { eksempel : String, klasse : String }


type Modell
    = Forside Graf
    | Begrep Begrepsside.Side Graf ValgteFormater
    | Spørring Sparql.Modell


type Melding
    = VelgFormat String
    | VelgKlasseformat String
    | GjenopprettFormat ValgteFormater
    | SparqlMelding Sparql.Melding
    | SparqlSvar Sparql.Svar


port lagreFormat : String -> Cmd msg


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
            ( if String.isEmpty flagg.iri then
                Forside graf

              else
                Begrep
                    { iri = flagg.iri, turtleSti = flagg.turtleSti, sider = flagg.sider, eksempler = flagg.eksempler, klasseskjemaer = flagg.klasseskjemaer }
                    graf
                    { eksempel = "", klasse = "" }
            , Cmd.none
            )


view : Modell -> Html Melding
view modell =
    case modell of
        Forside graf ->
            Begrepsside.forside graf

        Begrep side graf format ->
            Begrepsside.view VelgFormat VelgKlasseformat format graf side

        Spørring sparql ->
            Html.map SparqlMelding (Sparql.view sparql)


update : Melding -> Modell -> ( Modell, Cmd Melding )
update melding modell =
    case ( melding, modell ) of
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
            SparqlPort.mottaSparql SparqlSvar

        Begrep _ _ _ ->
            lagretFormat GjenopprettFormat

        Forside _ ->
            Sub.none
