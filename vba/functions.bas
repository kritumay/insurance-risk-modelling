Attribute VB_Name = "RiskModelFunctions"
'==============================================================================
' Insurance Risk Modelling — Custom VBA Functions
'
' These user-defined functions implement the distribution mathematics used
' throughout the model. They are called directly from worksheet cells, e.g.
'   =ParetoCDF(B12, $B$6, $B$5)
'
' Naming: CDF = cumulative distribution function, ICDF = inverse CDF,
'         PDF = probability density function.
'==============================================================================


'------------------------------------------------------------------------------
' PARETO — Cumulative Distribution Function
' Returns P(loss <= X). The shape parameter is estimated on the fly from the
' mean and minimum via the method-of-moments estimate  alpha = mean/(mean-min).
'------------------------------------------------------------------------------
Public Function ParetoCDF(X, Avg, Min)
    Shape = Avg / (Avg - Min)
    ParetoCDF = 1 - (Min / X) ^ Shape
End Function


'------------------------------------------------------------------------------
' PARETO — Inverse CDF (quantile function)
' Given a probability P, returns the loss value X below which losses fall with
' probability P. Used both for PML and as the sampling engine in the simulation.
'------------------------------------------------------------------------------
Public Function ParetoICDF(P, Avg, Min)
    Shape = Avg / (Avg - Min)
    ParetoICDF = Min / (1 - P) ^ (1 / Shape)
End Function


'------------------------------------------------------------------------------
' PARETO — Probability Density Function
' Used to compute per-observation likelihoods for model comparison.
'------------------------------------------------------------------------------
Public Function ParetoPDF(X, Avg, Min)
    Shape = Avg / (Avg - Min)
    ParetoPDF = Shape * (Min ^ Shape) / (X ^ (Shape + 1))
End Function


'------------------------------------------------------------------------------
' GAMMA — Probability Density Function
' Shape and scale are derived from the mean, variance and minimum, then the
' built-in GammaDist is evaluated on the shifted value (X - Min).
'------------------------------------------------------------------------------
Public Function GammaPDF(X, Avg, Vari, Min)
    ShapeParam = (Avg - Min) ^ 2 / Vari
    ScaleParam = Vari / (Avg - Min)
    GammaPDF = Application.WorksheetFunction.GammaDist(X - Min, ShapeParam, ScaleParam, False)
End Function


'------------------------------------------------------------------------------
' POISSON — Inverse CDF (quantile function)
' Given a probability P, returns the smallest claim count whose cumulative
' Poisson probability reaches P. For large averages it switches to a Normal
' approximation (Central Limit Theorem: mean = variance = Average) for speed.
'------------------------------------------------------------------------------
Public Function PoissonICDF(P, Average)
    If Average < 500 Then
        PoissonICDF = 0
        Do While Application.WorksheetFunction.Poisson(PoissonICDF, Average, True) < P
            PoissonICDF = PoissonICDF + 1
        Loop
    Else
        ' Normal approximation for large lambda: N(mean = Average, sd = sqrt(Average))
        PoissonICDF = Round(Application.WorksheetFunction.NormInv(P, Average, Average ^ 0.5), 0)
    End If
End Function


'------------------------------------------------------------------------------
' AGGREGATE PARETO CLAIM
' Convolutes (sums) NumberClaims independent Pareto-distributed claim severities.
' This is one simulated year's total loss in the Monte Carlo run.
'------------------------------------------------------------------------------
Public Function AggregateParetoClaim(Average, Minimum, NumberClaims)
    Randomize Timer
    AggregateParetoClaim = 0
    For i = 1 To NumberClaims
        AggregateParetoClaim = AggregateParetoClaim + ParetoICDF(Rnd(), Average, Minimum)
    Next i
End Function


'------------------------------------------------------------------------------
' AGGREGATE PARETO CLAIM WITH LIMIT
' As above, but each individual claim is capped at Limit — models a per-claim
' policy limit, the primary tool for controlling heavy-tail exposure.
'------------------------------------------------------------------------------
Public Function AggregateParetoClaimWithLimit(Average, Minimum, Limit, NumberClaims)
    Randomize Timer
    AggregateParetoClaimWithLimit = 0
    For i = 1 To NumberClaims
        RandomClaim = ParetoICDF(Rnd(), Average, Minimum)
        If (RandomClaim > Limit) Then RandomClaim = Limit
        AggregateParetoClaimWithLimit = AggregateParetoClaimWithLimit + RandomClaim
    Next i
End Function
