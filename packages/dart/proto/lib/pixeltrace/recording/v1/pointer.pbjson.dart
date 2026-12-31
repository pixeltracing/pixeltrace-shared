// This is a generated file - do not edit.
//
// Generated from pixeltrace/recording/v1/pointer.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports
// ignore_for_file: unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use pointerSamplesDescriptor instead')
const PointerSamples$json = {
  '1': 'PointerSamples',
  '2': [
    {
      '1': 'location',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.pixeltrace.recording.v1.PointSeries',
      '10': 'location'
    },
    {
      '1': 'down',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.pixeltrace.recording.v1.PointSeries',
      '10': 'down'
    },
    {
      '1': 'up',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.pixeltrace.recording.v1.PointSeries',
      '10': 'up'
    },
    {'1': 'exit_at_ms', '3': 4, '4': 3, '5': 13, '10': 'exitAtMs'},
  ],
};

/// Descriptor for `PointerSamples`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pointerSamplesDescriptor = $convert.base64Decode(
    'Cg5Qb2ludGVyU2FtcGxlcxJACghsb2NhdGlvbhgBIAEoCzIkLnBpeGVsdHJhY2UucmVjb3JkaW'
    '5nLnYxLlBvaW50U2VyaWVzUghsb2NhdGlvbhI4CgRkb3duGAIgASgLMiQucGl4ZWx0cmFjZS5y'
    'ZWNvcmRpbmcudjEuUG9pbnRTZXJpZXNSBGRvd24SNAoCdXAYAyABKAsyJC5waXhlbHRyYWNlLn'
    'JlY29yZGluZy52MS5Qb2ludFNlcmllc1ICdXASHAoKZXhpdF9hdF9tcxgEIAMoDVIIZXhpdEF0'
    'TXM=');

@$core.Deprecated('Use pointSeriesDescriptor instead')
const PointSeries$json = {
  '1': 'PointSeries',
  '2': [
    {'1': 'at_ms', '3': 1, '4': 3, '5': 13, '10': 'atMs'},
    {'1': 'x', '3': 2, '4': 3, '5': 2, '10': 'x'},
    {'1': 'y', '3': 3, '4': 3, '5': 2, '10': 'y'},
  ],
};

/// Descriptor for `PointSeries`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pointSeriesDescriptor = $convert.base64Decode(
    'CgtQb2ludFNlcmllcxITCgVhdF9tcxgBIAMoDVIEYXRNcxIMCgF4GAIgAygCUgF4EgwKAXkYAy'
    'ADKAJSAXk=');
