import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Utility class for US date and time formatting
/// Dates: MM/DD/YYYY format
/// Times: 12-hour format with AM/PM
class DateFormatUtils {
  // Private constructor to prevent instantiation
  DateFormatUtils._();

  /// Format date as MM/DD/YYYY (US format)
  static String formatDate(DateTime date) {
    return DateFormat('MM/dd/yyyy').format(date);
  }

  /// Format date with weekday as "Mon, MM/DD/YYYY"
  static String formatDateWithWeekday(DateTime date) {
    return DateFormat('EEE, MM/dd/yyyy').format(date);
  }

  /// Format time as h:mm AM/PM (12-hour format)
  static String formatTime(DateTime time) {
    return DateFormat('h:mm a').format(time);
  }

  /// Format TimeOfDay as h:mm AM/PM (12-hour format)
  static String formatTimeOfDay(TimeOfDay time) {
    final now = DateTime.now();
    final dateTime = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    return DateFormat('h:mm a').format(dateTime);
  }

  /// Format date and time as "MM/DD/YYYY h:mm AM/PM"
  static String formatDateTime(DateTime dateTime) {
    return '${formatDate(dateTime)} ${formatTime(dateTime)}';
  }

  /// Format date and time as "MM/DD/YYYY, h:mm AM/PM"
  static String formatDateTimeWithComma(DateTime dateTime) {
    return '${formatDate(dateTime)}, ${formatTime(dateTime)}';
  }

  /// Format a time range as "h:mm AM - h:mm PM"
  static String formatTimeRange(TimeOfDay start, TimeOfDay end) {
    return '${formatTimeOfDay(start)} - ${formatTimeOfDay(end)}';
  }

  /// Format date with full month name as "Month DD, YYYY"
  static String formatDateFull(DateTime date) {
    return DateFormat('MMMM dd, yyyy').format(date);
  }

  /// Format short date as "MM/DD"
  static String formatShortDate(DateTime date) {
    return DateFormat('MM/dd').format(date);
  }
}
