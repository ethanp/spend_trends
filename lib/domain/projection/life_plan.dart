import 'package:spend_trends/domain/projection/life_event.dart';

/// The life events the projection reads: which job and home apply on a day
/// (the latest-started one wins), and every child.
class LifePlan(List<LifeEvent> lifeEvents) {
  final List<LifeEvent> _latestStartedFirst = [...lifeEvents]
    ..sort((left, right) => right.startedOn.compareTo(left.startedOn));

  late final List<ChildBirth> children = [
    for (final lifeEvent in _latestStartedFirst)
      if (lifeEvent is ChildBirth) lifeEvent,
  ];

  /// Null when no job event applies (the projection then uses live take-home).
  Job? jobOn(DateTime day) => _latestApplying<Job>(day);

  /// Null when no home event applies.
  HomeOwnership? homeOn(DateTime day) => _latestApplying<HomeOwnership>(day);

  /// The home or rental lived in on [day]: whichever applying one started
  /// latest. Null when none applies.
  LifeEvent? residenceOn(DateTime day) {
    for (final lifeEvent in _latestStartedFirst) {
      if ((lifeEvent is HomeOwnership || lifeEvent is Rental) &&
          lifeEvent.appliesOn(day)) {
        return lifeEvent;
      }
    }
    return null;
  }

  /// The home lived in on [day]; null when renting or without a residence.
  HomeOwnership? homeLivedInOn(DateTime day) => switch (residenceOn(day)) {
    final HomeOwnership home => home,
    _ => null,
  };

  /// The rental lived in on [day]; null when in a home or without one.
  Rental? rentalOn(DateTime day) => switch (residenceOn(day)) {
    final Rental rental => rental,
    _ => null,
  };

  /// Yearly cost of every child in [year], today's dollars.
  double childCostsIn(int year) =>
      children.fold(0.0, (total, child) => total + child.costIn(year));

  int dependentsIn(int year) =>
      children.where((child) => child.isDependentIn(year)).length;

  /// The college-years part of [childCostsIn].
  double collegeCostsIn(int year) =>
      children.fold(0.0, (total, child) => total + child.collegeCostIn(year));

  /// This plan plus [residences], each applying from its start like any
  /// home or rental event; the saved life events are untouched.
  LifePlan withResidences(List<LifeEvent> residences) =>
      LifePlan([..._latestStartedFirst, ...residences]);

  T? _latestApplying<T extends LifeEvent>(DateTime day) {
    for (final lifeEvent in _latestStartedFirst) {
      if (lifeEvent is T && lifeEvent.appliesOn(day)) return lifeEvent;
    }
    return null;
  }
}
