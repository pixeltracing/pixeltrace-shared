// This is a generated file - do not edit.
//
// Generated from pixeltrace/coord/v1/events.proto.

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

@$core.Deprecated('Use pointerEventDescriptor instead')
const PointerEvent$json = {
  '1': 'PointerEvent',
  '2': [
    {'1': 'at_ms', '3': 1, '4': 1, '5': 13, '10': 'atMs'},
    {
      '1': 'location',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.pixeltrace.coord.v1.FramePoint',
      '9': 0,
      '10': 'location'
    },
    {
      '1': 'down',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.pixeltrace.coord.v1.FramePoint',
      '9': 0,
      '10': 'down'
    },
    {
      '1': 'up',
      '3': 4,
      '4': 1,
      '5': 11,
      '6': '.pixeltrace.coord.v1.FramePoint',
      '9': 0,
      '10': 'up'
    },
    {
      '1': 'exit',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.pixeltrace.coord.v1.PointerExit',
      '9': 0,
      '10': 'exit'
    },
  ],
  '8': [
    {'1': 'kind'},
  ],
};

/// Descriptor for `PointerEvent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pointerEventDescriptor = $convert.base64Decode(
    'CgxQb2ludGVyRXZlbnQSEwoFYXRfbXMYASABKA1SBGF0TXMSPQoIbG9jYXRpb24YAiABKAsyHy'
    '5waXhlbHRyYWNlLmNvb3JkLnYxLkZyYW1lUG9pbnRIAFIIbG9jYXRpb24SNQoEZG93bhgDIAEo'
    'CzIfLnBpeGVsdHJhY2UuY29vcmQudjEuRnJhbWVQb2ludEgAUgRkb3duEjEKAnVwGAQgASgLMh'
    '8ucGl4ZWx0cmFjZS5jb29yZC52MS5GcmFtZVBvaW50SABSAnVwEjYKBGV4aXQYBSABKAsyIC5w'
    'aXhlbHRyYWNlLmNvb3JkLnYxLlBvaW50ZXJFeGl0SABSBGV4aXRCBgoEa2luZA==');

@$core.Deprecated('Use framePointDescriptor instead')
const FramePoint$json = {
  '1': 'FramePoint',
  '2': [
    {'1': 'x', '3': 1, '4': 1, '5': 2, '10': 'x'},
    {'1': 'y', '3': 2, '4': 1, '5': 2, '10': 'y'},
  ],
};

/// Descriptor for `FramePoint`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List framePointDescriptor = $convert
    .base64Decode('CgpGcmFtZVBvaW50EgwKAXgYASABKAJSAXgSDAoBeRgCIAEoAlIBeQ==');

@$core.Deprecated('Use pointerExitDescriptor instead')
const PointerExit$json = {
  '1': 'PointerExit',
};

/// Descriptor for `PointerExit`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pointerExitDescriptor =
    $convert.base64Decode('CgtQb2ludGVyRXhpdA==');
