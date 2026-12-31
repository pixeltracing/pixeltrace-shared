import 'package:flutter/material.dart';

abstract final class AppColors {
  static const paper = Color(0xFFF5F4EF);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE7E5DD);
  static const ink = Color(0xFF17211D);
  static const muted = Color(0xFF6B7772);
  static const accent = Color(0xFF1F7A5C);
  static const accentSoft = Color(0xFFE3F1EB);
  static const deep = Color(0xFF12362B);
  static const deepHighlight = Color(0xFF1E5A47);
  static const onDeep = Color(0xFFF2F7F4);
  static const onDeepMuted = Color(0xFF9DBDB0);
  static const recording = Color(0xFFF2555A);
}

abstract final class AppText {
  static const _tabular = [FontFeature.tabularFigures()];

  static const wordmark = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );
  static const title = TextStyle(
    fontSize: 30,
    height: 1.15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.7,
  );
  static const subtitle = TextStyle(fontSize: 15, color: AppColors.muted);
  static const label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.muted,
  );
  static const figure = TextStyle(
    fontSize: 40,
    height: 1.1,
    fontWeight: FontWeight.w700,
    letterSpacing: -1,
    fontFeatures: _tabular,
  );
  static const body = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
  static const caption = TextStyle(fontSize: 13.5, color: AppColors.muted);
  static const cardLabel = TextStyle(
    fontSize: 12.5,
    color: AppColors.onDeepMuted,
  );
  static const cardValue = TextStyle(
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    color: AppColors.onDeep,
  );
  static const chip = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    color: AppColors.muted,
  );
  static const avatar = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
  static const bar = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.onDeep,
  );
  static const cardNumber = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.6,
    color: AppColors.onDeep,
    fontFeatures: _tabular,
  );
}

final appTheme = ThemeData(
  fontFamily: 'Figtree',
  scaffoldBackgroundColor: AppColors.paper,
  textTheme: const TextTheme(
    bodyMedium: TextStyle(fontSize: 15, height: 1.35, color: AppColors.ink),
  ),
);
