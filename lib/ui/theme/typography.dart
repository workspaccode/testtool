import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SecureappsTypography {
  // Headings & Display: JetBrains Mono
  static TextStyle displayXl({Color? color}) => GoogleFonts.jetBrainsMono(
        fontSize: 48,
        fontWeight: FontWeight.w700,
        height: 1.1,
        color: color,
      );

  static TextStyle displayLg({Color? color}) => GoogleFonts.jetBrainsMono(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        height: 1.15,
        color: color,
      );

  static TextStyle headingXl({Color? color}) => GoogleFonts.jetBrainsMono(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: color,
      );

  static TextStyle headingLg({Color? color}) => GoogleFonts.jetBrainsMono(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: color,
      );

  // Body & UI: IBM Plex Sans
  static TextStyle headingMd({Color? color}) => GoogleFonts.ibmPlexSans(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: color,
      );

  static TextStyle headingSm({Color? color}) => GoogleFonts.ibmPlexSans(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: color,
      );

  static TextStyle bodyLg({Color? color}) => GoogleFonts.ibmPlexSans(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.6,
        color: color,
      );

  static TextStyle bodyMd({Color? color}) => GoogleFonts.ibmPlexSans(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: color,
      );

  static TextStyle bodySm({Color? color}) => GoogleFonts.ibmPlexSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: color,
      );

  static TextStyle labelMd({Color? color}) => GoogleFonts.ibmPlexSans(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: color,
      );

  // Badges & Rules (UPPERCASE + letter spacing)
  static TextStyle labelSm({Color? color}) => GoogleFonts.ibmPlexSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.0,
        letterSpacing: 0.6,
        color: color,
      );

  // Code & Evidence: JetBrains Mono
  static TextStyle codeMd({Color? color}) => GoogleFonts.jetBrainsMono(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.7,
        color: color,
      );

  static TextStyle codeSm({Color? color}) => GoogleFonts.jetBrainsMono(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.6,
        color: color,
      );
}
