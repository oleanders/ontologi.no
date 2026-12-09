module SparqlHefte exposing (view, åpner)

import Html exposing (Html, button, form, text)
import Html.Attributes as A exposing (attribute, id, type_)
import Html.Events exposing (onClick)
import Sparql


åpner : msg -> String -> Html msg
åpner åpne tittel =
    button [ type_ "button", A.class "hefteknapp", attribute "aria-haspopup" "dialog", attribute "aria-controls" "sparql-hefte", onClick åpne ]
        [ text tittel ]


view : Sparql.Modell -> Html Sparql.Melding
view modell =
    Html.node "dialog"
        [ id "sparql-hefte", attribute "aria-labelledby" "heftetittel", attribute "closedby" "any" ]
        [ Html.div [ A.class "hefteramme" ]
            [ Html.div [ A.class "heftebok" ]
                [ Html.section [ A.class "hefteside venstreside" ]
                    [ Html.header [ A.class "heftehode" ] [ Html.h2 [ id "heftetittel" ] [ text "SPARQL" ] ]
                    , Html.div [ A.class "spørreside" ]
                        [ Html.p [] [ text "Spørringen kjøres lokalt mot ontologi.ttl." ]
                        , Sparql.redigering modell
                        ]
                    ]
                , Html.section [ A.class "hefteside høyreside", attribute "aria-label" "Resultat" ]
                    [ Html.div [ A.class "svarside" ]
                        [ Html.h3 [] [ text "Resultat" ], Sparql.resultat modell ]
                    ]
                , Html.div [ A.class "hefteblad", attribute "aria-hidden" "true" ] []
                , Html.div [ A.class "hefteperm", attribute "aria-hidden" "true" ]
                    [ Html.div [ A.class "permforside" ] [ Html.span [] [ text "SPARQL" ] ]
                    , Html.div [ A.class "perminnside" ] []
                    ]
                ]
            ]
        , form [ attribute "method" "dialog", A.class "heftelukk" ]
            [ button [ type_ "submit", A.autofocus True ] [ text "Lukk" ] ]
        ]
