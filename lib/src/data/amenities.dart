import 'package:flutter/material.dart';

/// Amenity keys the backend can filter on server-side (a subset of the
/// amenities shown on listing details — `storage` and `garden` are
/// display-only and not part of the backend's filterable set).
const filterableAmenityKeys = ['parking', 'elevator', 'furnished', 'balcony', 'air_conditioning'];

const amenityIcons = {
  'parking': Icons.local_parking_outlined,
  'elevator': Icons.elevator_outlined,
  'balcony': Icons.balcony_outlined,
  'storage': Icons.inventory_2_outlined,
  'furnished': Icons.chair_outlined,
  'garden': Icons.yard_outlined,
  'air_conditioning': Icons.ac_unit,
};

const amenityLabelsEn = {
  'parking': 'Parking',
  'elevator': 'Elevator',
  'balcony': 'Balcony',
  'storage': 'Storage',
  'furnished': 'Furnished',
  'garden': 'Garden',
  'air_conditioning': 'Air conditioning',
};

const amenityLabelsAr = {
  'parking': 'موقف سيارات',
  'elevator': 'مصعد',
  'balcony': 'شرفة',
  'storage': 'مخزن',
  'furnished': 'مفروشة',
  'garden': 'حديقة',
  'air_conditioning': 'تكييف',
};

/// Property types the backend accepts for the `propertyType` filter.
const propertyTypes = ['apartment', 'studio', 'villa', 'house', 'duplex', 'penthouse', 'office', 'commercial'];

const propertyTypeLabelsEn = {
  'apartment': 'Apartment',
  'studio': 'Studio',
  'villa': 'Villa',
  'house': 'House',
  'duplex': 'Duplex',
  'penthouse': 'Penthouse',
  'office': 'Office',
  'commercial': 'Commercial',
};

const propertyTypeLabelsAr = {
  'apartment': 'شقة',
  'studio': 'استوديو',
  'villa': 'فيلا',
  'house': 'منزل',
  'duplex': 'دوبلكس',
  'penthouse': 'بنتهاوس',
  'office': 'مكتب',
  'commercial': 'تجاري',
};
