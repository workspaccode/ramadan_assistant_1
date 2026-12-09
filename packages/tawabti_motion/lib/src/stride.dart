/// How far one step goes at a given pace.
///
/// Steps lengthen as the pace rises, so a jog (the men's harwala between
/// the green markers) covers more ground per step than a walk, and a tired
/// shuffle less. The default line is a generic adult: about 0.52 m at 85
/// steps a minute, 0.68 m at 110 and 1.03 m at 165. [SaiTracker] scales it
/// to the person from the laps they confirm.
class StrideModel {
  const StrideModel({
    this.intercept = -0.03,
    this.slope = 0.00643,
    this.shortest = 0.3,
    this.longest = 1.3,
  });

  /// Metres at zero cadence, on the fitted line.
  final double intercept;

  /// Metres gained per step-a-minute of cadence.
  final double slope;

  /// Bounds, so a stray cadence can't give a silly step.
  final double shortest, longest;

  /// The length of one step at [cadence] steps a minute.
  double metresPerStep(double cadence) =>
      (intercept + slope * cadence).clamp(shortest, longest).toDouble();
}
