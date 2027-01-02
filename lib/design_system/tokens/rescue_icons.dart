import 'package:material_ui/material_ui.dart';

/// Solid pictograms, always shown together with a word.
///
/// A cross is never red on white, because that emblem is protected by law.
abstract final class RescueIcons {
  static const acceptTask = Icons.assignment_turned_in;
  static const accessibility = Icons.accessible;
  static const attachment = Icons.attach_file;
  static const area = Icons.blur_circular;
  static const arrow = Icons.navigation;
  static const audio = Icons.audio_file;
  static const blockedRoad = Icons.remove_road;
  static const bluetoothOff = Icons.bluetooth_disabled;
  static const call = Icons.call;
  static const camera = Icons.photo_camera;
  static const cannotMove = Icons.airline_seat_flat;
  static const changeRole = Icons.switch_account;
  static const close = Icons.close;
  static const canMove = Icons.directions_walk;
  static const collapse = Icons.domain_disabled;
  static const compass = Icons.explore;
  static const confirm = Icons.check;
  static const coordinationCentre = Icons.domain;
  static const day = Icons.light_mode;
  static const delete = Icons.delete;
  static const distance = Icons.near_me;
  static const document = Icons.description;
  static const done = Icons.check_circle;
  static const doubt = Icons.question_mark;
  static const download = Icons.download_for_offline;
  static const downloaded = Icons.download_done;
  static const edit = Icons.edit;
  static const emergency = Icons.emergency;
  static const encrypting = Icons.enhanced_encryption;
  static const expired = Icons.timer_off;
  static const fewer = Icons.remove;
  static const fire = Icons.local_fire_department;
  static const flood = Icons.flood;
  static const full = Icons.inventory_2;
  static const hand = Icons.back_hand;
  static const handOver = Icons.swap_horiz;
  static const hazard = Icons.dangerous;
  static const here = Icons.my_location;
  static const hidden = Icons.visibility_off;
  static const home = Icons.home;
  static const hospital = Icons.local_hospital;
  static const identity = Icons.badge;
  static const info = Icons.info;
  static const injured = Icons.personal_injury;
  static const language = Icons.language;
  static const lock = Icons.lock;
  static const map = Icons.map;
  static const medical = Icons.medical_services;
  static const menu = Icons.menu;
  static const merge = Icons.merge_type;
  static const microphone = Icons.mic;
  static const missingPerson = Icons.person_search;
  static const more = Icons.add;
  static const network = Icons.hub;
  static const next = Icons.chevron_right;
  static const night = Icons.dark_mode;
  static const noPosition = Icons.location_disabled;
  static const now = Icons.update;
  static const offlineAccess = Icons.offline_bolt;
  static const otherPhones = Icons.devices_other;
  static const pause = Icons.pause;
  static const people = Icons.groups;
  static const person = Icons.person;
  static const pharmacy = Icons.local_pharmacy;
  static const phone = Icons.phone_android;
  static const photo = Icons.photo;
  static const photoLibrary = Icons.photo_library;
  static const pin = Icons.pin_drop;
  static const place = Icons.place;
  static const police = Icons.local_police;
  static const powerOrGas = Icons.bolt;
  static const practice = Icons.school;
  static const privacy = Icons.privacy_tip;
  static const problem = Icons.error;
  static const readiness = Icons.phonelink_setup;
  static const refused = Icons.block;
  static const register = Icons.cloud_sync;
  static const reports = Icons.fact_check;
  static const retry = Icons.refresh;
  static const roadCrash = Icons.car_crash;
  static const route = Icons.route;
  static const safePlace = Icons.shield;
  static const safety = Icons.health_and_safety;
  static const save = Icons.save;
  static const saveFile = Icons.save_alt;
  static const savedHere = Icons.phonelink_lock;
  static const seen = Icons.visibility;
  static const share = Icons.share;
  static const shelter = Icons.night_shelter;
  static const signIn = Icons.login;
  static const silent = Icons.volume_off;
  static const sos = Icons.sos;
  static const stop = Icons.stop;
  static const syncProblem = Icons.sync_problem;
  static const system = Icons.settings_suggest;
  static const task = Icons.assignment;
  static const text = Icons.notes;
  static const time = Icons.watch_later;
  static const trusted = Icons.verified_user;
  static const unknown = Icons.help;
  static const unlock = Icons.fingerprint;
  static const uploaded = Icons.cloud_upload;
  static const urgent = Icons.priority_high;
  static const verified = Icons.verified;
  static const video = Icons.videocam;
  static const videoLibrary = Icons.video_library;
  static const violence = Icons.security;
  static const warning = Icons.warning;
  static const write = Icons.edit_note;

  /// The sign of a photo or recording, by its kind in a report.
  static IconData forFile(String kind) => switch (kind) {
    'photo' => photo,
    'video' => video,
    'voiceNote' => microphone,
    'audio' => audio,
    _ => document,
  };

  /// The sign of an emergency, by its code in a report.
  static IconData forIncident(String? type) => switch (type) {
    'medical' => medical,
    'fire' => fire,
    'flood' => flood,
    'buildingCollapse' => collapse,
    'violence' => violence,
    'missingOrTrapped' => missingPerson,
    'road' => roadCrash,
    'powerOrGas' => powerOrGas,
    _ => emergency,
  };
}
