module Main exposing (main)

import Begrepsside
import Browser
import Dict exposing (Dict)
import Eksempler exposing (Eksempel)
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
    , sparqlKontekst : Maybe String
    }


type Modell
    = Begrep Begrepsside.Side Graf (Dict String String)
    | Spørring Sparql.Modell


type Melding
    = VelgFormat String String
    | SparqlMelding Sparql.Melding
    | SparqlSvar Sparql.Svar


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
            ( Begrep
                { iri = flagg.iri, turtleSti = flagg.turtleSti, sider = flagg.sider, eksempler = flagg.eksempler }
                (Rdf.fraUtsagn flagg.sider flagg.utsagn)
                Dict.empty
            , Cmd.none
            )


view : Modell -> Html Melding
view modell =
    case modell of
        Begrep side graf valgte ->
            Begrepsside.view VelgFormat valgte graf side

        Spørring sparql ->
            Html.map SparqlMelding (Sparql.view sparql)


update : Melding -> Modell -> ( Modell, Cmd Melding )
update melding modell =
    case ( melding, modell ) of
        ( VelgFormat id format, Begrep side graf valgte ) ->
            ( Begrep side graf (Dict.insert id format valgte), Cmd.none )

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
            Sub.none
