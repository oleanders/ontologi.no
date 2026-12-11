port module Main exposing (main)

import Begrepsside
import Browser
import Dict
import EgenModell
import Eksempler exposing (Eksempel)
import Html exposing (Html)
import Html.Lazy
import Klasseformater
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
    , forrigeReplikk : Maybe String
    }


type alias Sidevalg =
    { iri : String, turtleSti : String, klasseTurtle : Maybe String }


type alias Fil =
    { filnavn : String
    , modellSti : String
    , sider : List Sidelenke
    , utsagn : List Utsagn
    , side : Sidevalg
    }


type alias Kilde =
    { graf : Graf, filnavn : Maybe String, modellSti : String, forside : String }


type alias ValgteFormater =
    { eksempel : String, klasse : String }


type alias Modell =
    { kilde : Kilde
    , side : Side
    , format : ValgteFormater
    , sparql : Sparql.Modell
    , beskjed : String
    }


type Side
    = Forside (Maybe String)
    | Begrep Begrepsside.Side
    | Spørreside
    | Filvalg
    | Ressurser EgenModell.Ressurser


type Melding
    = VelgFormat String
    | VelgKlasseformat String
    | GjenopprettFormat ValgteFormater
    | ReplikkTrukket String
    | ÅpneHefte
    | SparqlMelding Sparql.Melding
    | SparqlSvar SparqlResultat.Svar
    | Filstatus String
    | Åpnet Fil
    | Naviger Sidevalg
    | VelgRessurs String


port lagreFormat : String -> Cmd msg


port lagreReplikk : String -> Cmd msg


port lagreKlasseformat : String -> Cmd msg


port lagretFormat : (ValgteFormater -> msg) -> Sub msg


port filstatus : (String -> msg) -> Sub msg


port modellLest : (Fil -> msg) -> Sub msg


port byttSide : (Sidevalg -> msg) -> Sub msg


main : Program (Maybe Flagg) Modell Melding
main =
    Browser.element
        { init = init
        , view = view
        , update = update
        , subscriptions = subscriptions
        }


init : Maybe Flagg -> ( Modell, Cmd Melding )
init start =
    let
        grunnmodell graf =
            { kilde = Kilde graf Nothing "/ontologi.ttl" "/"
            , side = Filvalg
            , format = ValgteFormater "" ""
            , sparql = Sparql.init Dict.empty "" Nothing
            , beskjed = ""
            }
    in
    case start of
        Nothing ->
            ( grunnmodell (Rdf.fraUtsagn [] []), Cmd.none )

        Just flagg ->
            let
                modell =
                    grunnmodell (Rdf.fraUtsagn flagg.sider flagg.utsagn)
            in
            case flagg.sparqlKontekst of
                Just sti ->
                    ( { modell | side = Spørreside, sparql = Sparql.init modell.kilde.graf.sider sti Nothing }, Cmd.none )

                Nothing ->
                    vis (Sidevalg flagg.iri flagg.turtleSti flagg.klasseTurtle) flagg.eksempler flagg.forrigeReplikk modell


vis : Sidevalg -> List Eksempel -> Maybe String -> Modell -> ( Modell, Cmd Melding )
vis valg eksempler forrige modell =
    let
        kilde =
            modell.kilde

        side =
            Dict.get valg.iri kilde.graf.sider

        sparql =
            Sparql.init kilde.graf.sider (Maybe.map .sti side |> Maybe.withDefault "") kilde.filnavn
    in
    case side of
        Just valgt ->
            let
                begrep =
                    { iri = valgt.iri
                    , turtleSti = valg.turtleSti
                    , modellSti = kilde.modellSti
                    , forside = kilde.forside
                    , eksempler = eksempler
                    , klasseskjemaer =
                        valg.klasseTurtle
                            |> Maybe.map (Klasseformater.formater kilde.graf valgt.iri)
                            |> Maybe.withDefault []
                    }
            in
            ( { modell | side = Begrep begrep, sparql = sparql }, Cmd.none )

        Nothing ->
            if Dict.isEmpty kilde.graf.sider then
                ( { modell | side = Ressurser (EgenModell.ressurser kilde.graf), sparql = sparql }, Cmd.none )

            else
                ( { modell | side = Forside Nothing, sparql = sparql }
                , Random.generate ReplikkTrukket (Toppfelt.trekkReplikk forrige)
                )


view : Modell -> Html Melding
view modell =
    Html.div []
        [ Html.Lazy.lazy4 visSide modell.kilde modell.side modell.format modell.beskjed
        , case modell.side of
            Spørreside ->
                Html.map SparqlMelding (Sparql.view modell.sparql)

            _ ->
                Html.map SparqlMelding (Html.Lazy.lazy SparqlHefte.view modell.sparql)
        ]


visSide : Kilde -> Side -> ValgteFormater -> String -> Html Melding
visSide kilde sidevisning format beskjed =
    let
        topp variant =
            Toppfelt.view kilde.forside variant

        medModell variant innhold =
            Html.div []
                [ topp variant
                , case kilde.filnavn of
                    Just filnavn ->
                        EgenModell.filfelt filnavn beskjed

                    Nothing ->
                        Html.text ""
                , innhold
                ]
    in
    case sidevisning of
        Forside replikk ->
            medModell (Toppfelt.Stort replikk) (Temaoversikt.view ÅpneHefte (kilde.filnavn /= Nothing) kilde.graf)

        Begrep side ->
            medModell Toppfelt.Kompakt (Begrepsside.view ÅpneHefte VelgFormat VelgKlasseformat format kilde.graf side)

        Spørreside ->
            topp Toppfelt.Kompakt

        Filvalg ->
            Html.div [] [ topp Toppfelt.Kompakt, EgenModell.filvalg beskjed ]

        Ressurser data ->
            medModell Toppfelt.Kompakt (EgenModell.visRessurser ÅpneHefte VelgRessurs kilde.graf data)


update : Melding -> Modell -> ( Modell, Cmd Melding )
update melding modell =
    let
        format =
            modell.format
    in
    case ( melding, modell.side ) of
        ( Filstatus beskjed, _ ) ->
            ( { modell | beskjed = beskjed }, Cmd.none )

        ( Åpnet fil, _ ) ->
            let
                kilde =
                    Kilde (Rdf.fraUtsagn fil.sider fil.utsagn) (Just fil.filnavn) fil.modellSti "#oversikt"
            in
            vis fil.side [] Nothing { modell | kilde = kilde, beskjed = "" }

        ( Naviger valg, _ ) ->
            vis valg [] Nothing { modell | beskjed = "" }

        ( VelgRessurs id, Ressurser data ) ->
            ( { modell | side = Ressurser { data | valgt = id } }, Cmd.none )

        ( ReplikkTrukket replikk, Forside _ ) ->
            ( { modell | side = Forside (Just replikk) }, lagreReplikk replikk )

        ( VelgFormat nytt, Begrep _ ) ->
            ( { modell | format = { format | eksempel = nytt } }, lagreFormat nytt )

        ( VelgKlasseformat nytt, Begrep _ ) ->
            ( { modell | format = { format | klasse = nytt } }, lagreKlasseformat nytt )

        ( GjenopprettFormat nytt, _ ) ->
            ( { modell | format = nytt }, Cmd.none )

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
subscriptions _ =
    Sub.batch
        [ SparqlPort.mottaSparql (SparqlResultat.les >> SparqlSvar)
        , lagretFormat GjenopprettFormat
        , filstatus Filstatus
        , modellLest Åpnet
        , byttSide Naviger
        ]
