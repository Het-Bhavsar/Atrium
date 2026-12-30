// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

/// Fitness numbers from pulse, age, weight and the usual resting pulse (#30). Published relations, each an estimate for
/// a healthy adult and not a laboratory test; the screens say "estimate". Pure Dart.
///
///   VO2 max    15.3 x maximum pulse / resting pulse, ml/kg/min          Uth et al., Eur J Appl Physiol 2004
///   live VO2   3.5 + reserve x (VO2 max - 3.5)                          Swain and Leutholtz, Med Sci Sports Exerc 1997
///              (the share of heart-rate reserve in use equals the share of VO2 reserve)
///   energy     about 5 kcal per litre of oxygen
///   recovery   pulse at the end of a workout minus pulse 60 s later     Cole et al., N Engl J Med 1999 (the measure)
library;

import 'package:atrium/features/insights/domain/scores.dart';

/// Oxygen use at rest, ml/kg/min (one MET).
const double restingVo2 = 3.5;

/// ml/kg/min, or null without a plausible resting pulse and an age. Without an age the maximum pulse is a guess, and
/// so would be the answer.
double? vo2MaxEstimate({required double restingBpm, required int? age}) {
  if (age == null || restingBpm.isNaN || restingBpm < 30 || restingBpm > 110) return null;
  return (15.3 * maxHeartRate(age) / restingBpm).clamp(15, 90).toDouble();
}

/// Share of heart-rate reserve in use, 0 to 1.
double reserveUsed(double bpm, {required double rest, required double max}) => max <= rest ? 0 : ((bpm - rest) / (max - rest)).clamp(0, 1).toDouble();

/// ml/kg/min right now.
double liveVo2(double bpm, {required double rest, required double max, required double vo2Max}) =>
    restingVo2 + reserveUsed(bpm, rest: rest, max: max) * (vo2Max - restingVo2);

/// kcal used in one minute at [vo2] ml/kg/min.
double kcalPerMinute(double vo2, {required double weightKg}) => vo2 * weightKg / 1000 * 5;
