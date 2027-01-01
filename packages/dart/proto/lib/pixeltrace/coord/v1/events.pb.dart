// This is a generated file - do not edit.
//
// Generated from pixeltrace/coord/v1/events.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:protobuf/protobuf.dart' as $pb;

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

enum PointerEvent_Kind { location, down, up, exit, notSet }

/// Information about a pointer event.
class PointerEvent extends $pb.GeneratedMessage {
  factory PointerEvent({
    $core.int? atMs,
    FramePoint? location,
    FramePoint? down,
    FramePoint? up,
    PointerExit? exit,
  }) {
    final result = PointerEvent._();
    if (atMs != null) result.atMs = atMs;
    if (location != null) result.location = location;
    if (down != null) result.down = down;
    if (up != null) result.up = up;
    if (exit != null) result.exit = exit;
    return result;
  }

  PointerEvent._();

  factory PointerEvent.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PointerEvent()..mergeFromBuffer(data, registry);
  factory PointerEvent.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PointerEvent()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, PointerEvent_Kind> _PointerEvent_KindByTag =
      {
    2: PointerEvent_Kind.location,
    3: PointerEvent_Kind.down,
    4: PointerEvent_Kind.up,
    5: PointerEvent_Kind.exit,
    0: PointerEvent_Kind.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PointerEvent',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'pixeltrace.coord.v1'),
      createEmptyInstance: PointerEvent.$_createMessage)
    ..oo(0, [2, 3, 4, 5])
    ..aI(1, _omitFieldNames ? '' : 'atMs', fieldType: $pb.PbFieldType.OU3)
    ..aOM<FramePoint>(2, _omitFieldNames ? '' : 'location',
        subBuilder: FramePoint.$_createMessage)
    ..aOM<FramePoint>(3, _omitFieldNames ? '' : 'down',
        subBuilder: FramePoint.$_createMessage)
    ..aOM<FramePoint>(4, _omitFieldNames ? '' : 'up',
        subBuilder: FramePoint.$_createMessage)
    ..aOM<PointerExit>(5, _omitFieldNames ? '' : 'exit',
        subBuilder: PointerExit.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PointerEvent clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PointerEvent copyWith(void Function(PointerEvent) updates) =>
      super.copyWith((message) => updates(message as PointerEvent))
          as PointerEvent;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PointerEvent() / PointerEvent.new instead')
  static PointerEvent create() => PointerEvent._();
  static $pb.GeneratedMessage $_createMessage() => PointerEvent._();
  @$core.override
  PointerEvent createEmptyInstance() => PointerEvent._();
  @$core.pragma('dart2js:noInline')
  static PointerEvent getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PointerEvent>(
          PointerEvent.$_createMessage);
  static PointerEvent? _defaultInstance;

  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  PointerEvent_Kind whichKind() => _PointerEvent_KindByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  void clearKind() => $_clearField($_whichOneof(0));

  /// time (ms) from the start of the fragment that carries the event.
  @$pb.TagNumber(1)
  $core.int get atMs => $_getIZ(0);
  @$pb.TagNumber(1)
  set atMs($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAtMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearAtMs() => $_clearField(1);

  /// Where the pointer is.
  @$pb.TagNumber(2)
  FramePoint get location => $_getN(1);
  @$pb.TagNumber(2)
  set location(FramePoint value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasLocation() => $_has(1);
  @$pb.TagNumber(2)
  void clearLocation() => $_clearField(2);
  @$pb.TagNumber(2)
  FramePoint ensureLocation() => $_ensure(1);

  /// A mouse button or a finger went down.
  @$pb.TagNumber(3)
  FramePoint get down => $_getN(2);
  @$pb.TagNumber(3)
  set down(FramePoint value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasDown() => $_has(2);
  @$pb.TagNumber(3)
  void clearDown() => $_clearField(3);
  @$pb.TagNumber(3)
  FramePoint ensureDown() => $_ensure(2);

  /// It came up again, or the press was cancelled.
  @$pb.TagNumber(4)
  FramePoint get up => $_getN(3);
  @$pb.TagNumber(4)
  set up(FramePoint value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasUp() => $_has(3);
  @$pb.TagNumber(4)
  void clearUp() => $_clearField(4);
  @$pb.TagNumber(4)
  FramePoint ensureUp() => $_ensure(3);

  /// The pointer left the captured view. It is not on screen again until the
  /// next event.
  @$pb.TagNumber(5)
  PointerExit get exit => $_getN(4);
  @$pb.TagNumber(5)
  set exit(PointerExit value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasExit() => $_has(4);
  @$pb.TagNumber(5)
  void clearExit() => $_clearField(5);
  @$pb.TagNumber(5)
  PointerExit ensureExit() => $_ensure(4);
}

/// Normalized frame coordinates: `x` and `y` in [0,1] across the encoded frame,
/// from its top left corner.
class FramePoint extends $pb.GeneratedMessage {
  factory FramePoint({
    $core.double? x,
    $core.double? y,
  }) {
    final result = FramePoint._();
    if (x != null) result.x = x;
    if (y != null) result.y = y;
    return result;
  }

  FramePoint._();

  factory FramePoint.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      FramePoint()..mergeFromBuffer(data, registry);
  factory FramePoint.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      FramePoint()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'FramePoint',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'pixeltrace.coord.v1'),
      createEmptyInstance: FramePoint.$_createMessage)
    ..aD(1, _omitFieldNames ? '' : 'x', fieldType: $pb.PbFieldType.OF)
    ..aD(2, _omitFieldNames ? '' : 'y', fieldType: $pb.PbFieldType.OF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  FramePoint clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  FramePoint copyWith(void Function(FramePoint) updates) =>
      super.copyWith((message) => updates(message as FramePoint)) as FramePoint;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use FramePoint() / FramePoint.new instead')
  static FramePoint create() => FramePoint._();
  static $pb.GeneratedMessage $_createMessage() => FramePoint._();
  @$core.override
  FramePoint createEmptyInstance() => FramePoint._();
  @$core.pragma('dart2js:noInline')
  static FramePoint getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<FramePoint>(FramePoint.$_createMessage);
  static FramePoint? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get x => $_getN(0);
  @$pb.TagNumber(1)
  set x($core.double value) => $_setFloat(0, value);
  @$pb.TagNumber(1)
  $core.bool hasX() => $_has(0);
  @$pb.TagNumber(1)
  void clearX() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get y => $_getN(1);
  @$pb.TagNumber(2)
  set y($core.double value) => $_setFloat(1, value);
  @$pb.TagNumber(2)
  $core.bool hasY() => $_has(1);
  @$pb.TagNumber(2)
  void clearY() => $_clearField(2);
}

class PointerExit extends $pb.GeneratedMessage {
  factory PointerExit() => PointerExit._();

  PointerExit._();

  factory PointerExit.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PointerExit()..mergeFromBuffer(data, registry);
  factory PointerExit.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PointerExit()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PointerExit',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'pixeltrace.coord.v1'),
      createEmptyInstance: PointerExit.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PointerExit clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PointerExit copyWith(void Function(PointerExit) updates) =>
      super.copyWith((message) => updates(message as PointerExit))
          as PointerExit;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PointerExit() / PointerExit.new instead')
  static PointerExit create() => PointerExit._();
  static $pb.GeneratedMessage $_createMessage() => PointerExit._();
  @$core.override
  PointerExit createEmptyInstance() => PointerExit._();
  @$core.pragma('dart2js:noInline')
  static PointerExit getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PointerExit>(
          PointerExit.$_createMessage);
  static PointerExit? _defaultInstance;
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
