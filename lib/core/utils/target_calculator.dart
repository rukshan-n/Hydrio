/// Recommended daily water target, in mL.
///
/// Per the spec the target depends on gender only; age has no effect.
/// Female 2,200 mL, Male 3,000 mL, anything else 2,500 mL.
int recommendedDailyTargetMl(String gender) {
  switch (gender.toLowerCase()) {
    case 'female':
      return 2200;
    case 'male':
      return 3000;
    default:
      return 2500;
  }
}
