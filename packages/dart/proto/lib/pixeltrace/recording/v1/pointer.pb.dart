// This is a generated file - do not edit.
//
// Generated from pixeltrace/recording/v1/pointer.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:protobuf/protobuf.dart' as $pb;

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

/// Pointer data of one session, stored as along with the session's video.
class PointerSamples extends $pb.GeneratedMessage {
  factory PointerSamples({
    PointSeries? location,
    PointSeries? down,
    PointSeries? up,
    $core.Iterable<$core.int>? exitAtMs,
  }) {
    final result = PointerSamples._();
    if (location != null) result.location = location;
    if (down != null) result.down = down;
    if (up != null) result.up = up;
    if (exitAtMs != null) result.exitAtMs.addAll(exitAtMs);
    return result;
  }

  PointerSamples._();

  factory PointerSamples.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PointerSamples()..mergeFromBuffer(data, registry);
  factory PointerSamples.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PointerSamples()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PointerSamples',
      package: const $pb.PackageName(
          _omitMessageNames ? '' : 'pixeltrace.recording.v1'),
      createEmptyInstance: PointerSamples.$_createMessage)
    ..aOM<PointSeries>(1, _omitFieldNames ? '' : 'location',
        subBuilder: PointSeries.$_createMessage)
    ..aOM<PointSeries>(2, _omitFieldNames ? '' : 'down',
        subBuilder: PointSeries.$_createMessage)
    ..aOM<PointSeries>(3, _omitFieldNames ? '' : 'up',
        subBuilder: PointSeries.$_createMessage)
    ..p<$core.int>(4, _omitFieldNames ? '' : 'exitAtMs', $pb.PbFieldType.KU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PointerSamples clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PointerSamples copyWith(void Function(PointerSamples) updates) =>
      super.copyWith((message) => updates(message as PointerSamples))
          as PointerSamples;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PointerSamples() / PointerSamples.new instead')
  static PointerSamples create() => PointerSamples._();
  static $pb.GeneratedMessage $_createMessage() => PointerSamples._();
  @$core.override
  PointerSamples createEmptyInstance() => PointerSamples._();
  @$core.pragma('dart2js:noInline')
  static PointerSamples getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PointerSamples>(
          PointerSamples.$_createMessage);
  static PointerSamples? _defaultInstance;

  /// Where the pointer was, in time order.
  @$pb.TagNumber(1)
  PointSeries get location => $_getN(0);
  @$pb.TagNumber(1)
  set location(PointSeries value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasLocation() => $_has(0);
  @$pb.TagNumber(1)
  void clearLocation() => $_clearField(1);
  @$pb.TagNumber(1)
  PointSeries ensureLocation() => $_ensure(0);

  /// Where a pointer went down and up. The two are not paired: a press can end
  /// with no up (e.g. capture stopped while it was held).
  @$pb.TagNumber(2)
  PointSeries get down => $_getN(1);
  @$pb.TagNumber(2)
  set down(PointSeries value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasDown() => $_has(1);
  @$pb.TagNumber(2)
  void clearDown() => $_clearField(2);
  @$pb.TagNumber(2)
  PointSeries ensureDown() => $_ensure(1);

  @$pb.TagNumber(3)
  PointSeries get up => $_getN(2);
  @$pb.TagNumber(3)
  set up(PointSeries value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasUp() => $_has(2);
  @$pb.TagNumber(3)
  void clearUp() => $_clearField(3);
  @$pb.TagNumber(3)
  PointSeries ensureUp() => $_ensure(2);

  /// When the pointer left the captured view, as ms from the start of the
  /// recording. It is not on screen again until the next location.
  @$pb.TagNumber(4)
  $pb.PbList<$core.int> get exitAtMs => $_getList(3);
}

/// Timed positions, in columns: point i is (at_ms[i], x[i], y[i]), and the
/// three have the same length.
///
/// `at_ms` is ms from the start of the recording, in increasing order. `x` and
/// `y` run from 0 to 1 across the video frame, from its top left corner.
class PointSeries extends $pb.GeneratedMessage {
  factory PointSeries({
    $core.Iterable<$core.int>? atMs,
    $core.Iterable<$core.double>? x,
    $core.Iterable<$core.double>? y,
  }) {
    final result = PointSeries._();
    if (atMs != null) result.atMs.addAll(atMs);
    if (x != null) result.x.addAll(x);
    if (y != null) result.y.addAll(y);
    return result;
  }

  PointSeries._();

  factory PointSeries.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PointSeries()..mergeFromBuffer(data, registry);
  factory PointSeries.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PointSeries()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PointSeries',
      package: const $pb.PackageName(
          _omitMessageNames ? '' : 'pixeltrace.recording.v1'),
      createEmptyInstance: PointSeries.$_createMessage)
    ..p<$core.int>(1, _omitFieldNames ? '' : 'atMs', $pb.PbFieldType.KU3)
    ..p<$core.double>(2, _omitFieldNames ? '' : 'x', $pb.PbFieldType.KF)
    ..p<$core.double>(3, _omitFieldNames ? '' : 'y', $pb.PbFieldType.KF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PointSeries clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PointSeries copyWith(void Function(PointSeries) updates) =>
      super.copyWith((message) => updates(message as PointSeries))
          as PointSeries;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PointSeries() / PointSeries.new instead')
  static PointSeries create() => PointSeries._();
  static $pb.GeneratedMessage $_createMessage() => PointSeries._();
  @$core.override
  PointSeries createEmptyInstance() => PointSeries._();
  @$core.pragma('dart2js:noInline')
  static PointSeries getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PointSeries>(
          PointSeries.$_createMessage);
  static PointSeries? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<$core.int> get atMs => $_getList(0);

  @$pb.TagNumber(2)
  $pb.PbList<$core.double> get x => $_getList(1);

  @$pb.TagNumber(3)
  $pb.PbList<$core.double> get y => $_getList(2);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
