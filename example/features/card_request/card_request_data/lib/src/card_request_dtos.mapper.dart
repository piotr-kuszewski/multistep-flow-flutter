// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'card_request_dtos.dart';

class CardOfferDtoMapper extends ClassMapperBase<CardOfferDto> {
  CardOfferDtoMapper._();

  static CardOfferDtoMapper? _instance;
  static CardOfferDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = CardOfferDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'CardOfferDto';

  static String _$id(CardOfferDto v) => v.id;
  static const Field<CardOfferDto, String> _f$id = Field('id', _$id);
  static String _$name(CardOfferDto v) => v.name;
  static const Field<CardOfferDto, String> _f$name = Field('name', _$name);
  static String _$description(CardOfferDto v) => v.description;
  static const Field<CardOfferDto, String> _f$description = Field(
    'description',
    _$description,
  );
  static int _$creditLimit(CardOfferDto v) => v.creditLimit;
  static const Field<CardOfferDto, int> _f$creditLimit = Field(
    'creditLimit',
    _$creditLimit,
  );
  static int _$monthlyFee(CardOfferDto v) => v.monthlyFee;
  static const Field<CardOfferDto, int> _f$monthlyFee = Field(
    'monthlyFee',
    _$monthlyFee,
  );

  @override
  final MappableFields<CardOfferDto> fields = const {
    #id: _f$id,
    #name: _f$name,
    #description: _f$description,
    #creditLimit: _f$creditLimit,
    #monthlyFee: _f$monthlyFee,
  };

  static CardOfferDto _instantiate(DecodingData data) {
    return CardOfferDto(
      id: data.dec(_f$id),
      name: data.dec(_f$name),
      description: data.dec(_f$description),
      creditLimit: data.dec(_f$creditLimit),
      monthlyFee: data.dec(_f$monthlyFee),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static CardOfferDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<CardOfferDto>(map);
  }

  static CardOfferDto fromJson(String json) {
    return ensureInitialized().decodeJson<CardOfferDto>(json);
  }
}

mixin CardOfferDtoMappable {
  String toJson() {
    return CardOfferDtoMapper.ensureInitialized().encodeJson<CardOfferDto>(
      this as CardOfferDto,
    );
  }

  Map<String, dynamic> toMap() {
    return CardOfferDtoMapper.ensureInitialized().encodeMap<CardOfferDto>(
      this as CardOfferDto,
    );
  }

  CardOfferDtoCopyWith<CardOfferDto, CardOfferDto, CardOfferDto> get copyWith =>
      _CardOfferDtoCopyWithImpl<CardOfferDto, CardOfferDto>(
        this as CardOfferDto,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return CardOfferDtoMapper.ensureInitialized().stringifyValue(
      this as CardOfferDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return CardOfferDtoMapper.ensureInitialized().equalsValue(
      this as CardOfferDto,
      other,
    );
  }

  @override
  int get hashCode {
    return CardOfferDtoMapper.ensureInitialized().hashValue(
      this as CardOfferDto,
    );
  }
}

extension CardOfferDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, CardOfferDto, $Out> {
  CardOfferDtoCopyWith<$R, CardOfferDto, $Out> get $asCardOfferDto =>
      $base.as((v, t, t2) => _CardOfferDtoCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class CardOfferDtoCopyWith<$R, $In extends CardOfferDto, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({
    String? id,
    String? name,
    String? description,
    int? creditLimit,
    int? monthlyFee,
  });
  CardOfferDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _CardOfferDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, CardOfferDto, $Out>
    implements CardOfferDtoCopyWith<$R, CardOfferDto, $Out> {
  _CardOfferDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<CardOfferDto> $mapper =
      CardOfferDtoMapper.ensureInitialized();
  @override
  $R call({
    String? id,
    String? name,
    String? description,
    int? creditLimit,
    int? monthlyFee,
  }) => $apply(
    FieldCopyWithData({
      if (id != null) #id: id,
      if (name != null) #name: name,
      if (description != null) #description: description,
      if (creditLimit != null) #creditLimit: creditLimit,
      if (monthlyFee != null) #monthlyFee: monthlyFee,
    }),
  );
  @override
  CardOfferDto $make(CopyWithData data) => CardOfferDto(
    id: data.get(#id, or: $value.id),
    name: data.get(#name, or: $value.name),
    description: data.get(#description, or: $value.description),
    creditLimit: data.get(#creditLimit, or: $value.creditLimit),
    monthlyFee: data.get(#monthlyFee, or: $value.monthlyFee),
  );

  @override
  CardOfferDtoCopyWith<$R2, CardOfferDto, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _CardOfferDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class OffersPayloadDtoMapper extends ClassMapperBase<OffersPayloadDto> {
  OffersPayloadDtoMapper._();

  static OffersPayloadDtoMapper? _instance;
  static OffersPayloadDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = OffersPayloadDtoMapper._());
      CardOfferDtoMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'OffersPayloadDto';

  static List<CardOfferDto> _$offers(OffersPayloadDto v) => v.offers;
  static const Field<OffersPayloadDto, List<CardOfferDto>> _f$offers = Field(
    'offers',
    _$offers,
  );

  @override
  final MappableFields<OffersPayloadDto> fields = const {#offers: _f$offers};

  static OffersPayloadDto _instantiate(DecodingData data) {
    return OffersPayloadDto(offers: data.dec(_f$offers));
  }

  @override
  final Function instantiate = _instantiate;

  static OffersPayloadDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<OffersPayloadDto>(map);
  }

  static OffersPayloadDto fromJson(String json) {
    return ensureInitialized().decodeJson<OffersPayloadDto>(json);
  }
}

mixin OffersPayloadDtoMappable {
  String toJson() {
    return OffersPayloadDtoMapper.ensureInitialized()
        .encodeJson<OffersPayloadDto>(this as OffersPayloadDto);
  }

  Map<String, dynamic> toMap() {
    return OffersPayloadDtoMapper.ensureInitialized()
        .encodeMap<OffersPayloadDto>(this as OffersPayloadDto);
  }

  OffersPayloadDtoCopyWith<OffersPayloadDto, OffersPayloadDto, OffersPayloadDto>
  get copyWith =>
      _OffersPayloadDtoCopyWithImpl<OffersPayloadDto, OffersPayloadDto>(
        this as OffersPayloadDto,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return OffersPayloadDtoMapper.ensureInitialized().stringifyValue(
      this as OffersPayloadDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return OffersPayloadDtoMapper.ensureInitialized().equalsValue(
      this as OffersPayloadDto,
      other,
    );
  }

  @override
  int get hashCode {
    return OffersPayloadDtoMapper.ensureInitialized().hashValue(
      this as OffersPayloadDto,
    );
  }
}

extension OffersPayloadDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, OffersPayloadDto, $Out> {
  OffersPayloadDtoCopyWith<$R, OffersPayloadDto, $Out>
  get $asOffersPayloadDto =>
      $base.as((v, t, t2) => _OffersPayloadDtoCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class OffersPayloadDtoCopyWith<$R, $In extends OffersPayloadDto, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  ListCopyWith<
    $R,
    CardOfferDto,
    CardOfferDtoCopyWith<$R, CardOfferDto, CardOfferDto>
  >
  get offers;
  $R call({List<CardOfferDto>? offers});
  OffersPayloadDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _OffersPayloadDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, OffersPayloadDto, $Out>
    implements OffersPayloadDtoCopyWith<$R, OffersPayloadDto, $Out> {
  _OffersPayloadDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<OffersPayloadDto> $mapper =
      OffersPayloadDtoMapper.ensureInitialized();
  @override
  ListCopyWith<
    $R,
    CardOfferDto,
    CardOfferDtoCopyWith<$R, CardOfferDto, CardOfferDto>
  >
  get offers => ListCopyWith(
    $value.offers,
    (v, t) => v.copyWith.$chain(t),
    (v) => call(offers: v),
  );
  @override
  $R call({List<CardOfferDto>? offers}) =>
      $apply(FieldCopyWithData({if (offers != null) #offers: offers}));
  @override
  OffersPayloadDto $make(CopyWithData data) =>
      OffersPayloadDto(offers: data.get(#offers, or: $value.offers));

  @override
  OffersPayloadDtoCopyWith<$R2, OffersPayloadDto, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _OffersPayloadDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class SelectedOfferDtoMapper extends ClassMapperBase<SelectedOfferDto> {
  SelectedOfferDtoMapper._();

  static SelectedOfferDtoMapper? _instance;
  static SelectedOfferDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SelectedOfferDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'SelectedOfferDto';

  static String? _$offerId(SelectedOfferDto v) => v.offerId;
  static const Field<SelectedOfferDto, String> _f$offerId = Field(
    'offerId',
    _$offerId,
    opt: true,
  );

  @override
  final MappableFields<SelectedOfferDto> fields = const {#offerId: _f$offerId};

  static SelectedOfferDto _instantiate(DecodingData data) {
    return SelectedOfferDto(offerId: data.dec(_f$offerId));
  }

  @override
  final Function instantiate = _instantiate;

  static SelectedOfferDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<SelectedOfferDto>(map);
  }

  static SelectedOfferDto fromJson(String json) {
    return ensureInitialized().decodeJson<SelectedOfferDto>(json);
  }
}

mixin SelectedOfferDtoMappable {
  String toJson() {
    return SelectedOfferDtoMapper.ensureInitialized()
        .encodeJson<SelectedOfferDto>(this as SelectedOfferDto);
  }

  Map<String, dynamic> toMap() {
    return SelectedOfferDtoMapper.ensureInitialized()
        .encodeMap<SelectedOfferDto>(this as SelectedOfferDto);
  }

  SelectedOfferDtoCopyWith<SelectedOfferDto, SelectedOfferDto, SelectedOfferDto>
  get copyWith =>
      _SelectedOfferDtoCopyWithImpl<SelectedOfferDto, SelectedOfferDto>(
        this as SelectedOfferDto,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return SelectedOfferDtoMapper.ensureInitialized().stringifyValue(
      this as SelectedOfferDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return SelectedOfferDtoMapper.ensureInitialized().equalsValue(
      this as SelectedOfferDto,
      other,
    );
  }

  @override
  int get hashCode {
    return SelectedOfferDtoMapper.ensureInitialized().hashValue(
      this as SelectedOfferDto,
    );
  }
}

extension SelectedOfferDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SelectedOfferDto, $Out> {
  SelectedOfferDtoCopyWith<$R, SelectedOfferDto, $Out>
  get $asSelectedOfferDto =>
      $base.as((v, t, t2) => _SelectedOfferDtoCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class SelectedOfferDtoCopyWith<$R, $In extends SelectedOfferDto, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({String? offerId});
  SelectedOfferDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _SelectedOfferDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SelectedOfferDto, $Out>
    implements SelectedOfferDtoCopyWith<$R, SelectedOfferDto, $Out> {
  _SelectedOfferDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SelectedOfferDto> $mapper =
      SelectedOfferDtoMapper.ensureInitialized();
  @override
  $R call({Object? offerId = $none}) =>
      $apply(FieldCopyWithData({if (offerId != $none) #offerId: offerId}));
  @override
  SelectedOfferDto $make(CopyWithData data) =>
      SelectedOfferDto(offerId: data.get(#offerId, or: $value.offerId));

  @override
  SelectedOfferDtoCopyWith<$R2, SelectedOfferDto, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _SelectedOfferDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class PersonalDataInputDtoMapper extends ClassMapperBase<PersonalDataInputDto> {
  PersonalDataInputDtoMapper._();

  static PersonalDataInputDtoMapper? _instance;
  static PersonalDataInputDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = PersonalDataInputDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'PersonalDataInputDto';

  static String _$fullName(PersonalDataInputDto v) => v.fullName;
  static const Field<PersonalDataInputDto, String> _f$fullName = Field(
    'fullName',
    _$fullName,
    opt: true,
    def: '',
  );
  static int _$monthlyIncome(PersonalDataInputDto v) => v.monthlyIncome;
  static const Field<PersonalDataInputDto, int> _f$monthlyIncome = Field(
    'monthlyIncome',
    _$monthlyIncome,
    opt: true,
    def: 0,
  );

  @override
  final MappableFields<PersonalDataInputDto> fields = const {
    #fullName: _f$fullName,
    #monthlyIncome: _f$monthlyIncome,
  };

  static PersonalDataInputDto _instantiate(DecodingData data) {
    return PersonalDataInputDto(
      fullName: data.dec(_f$fullName),
      monthlyIncome: data.dec(_f$monthlyIncome),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static PersonalDataInputDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<PersonalDataInputDto>(map);
  }

  static PersonalDataInputDto fromJson(String json) {
    return ensureInitialized().decodeJson<PersonalDataInputDto>(json);
  }
}

mixin PersonalDataInputDtoMappable {
  String toJson() {
    return PersonalDataInputDtoMapper.ensureInitialized()
        .encodeJson<PersonalDataInputDto>(this as PersonalDataInputDto);
  }

  Map<String, dynamic> toMap() {
    return PersonalDataInputDtoMapper.ensureInitialized()
        .encodeMap<PersonalDataInputDto>(this as PersonalDataInputDto);
  }

  PersonalDataInputDtoCopyWith<
    PersonalDataInputDto,
    PersonalDataInputDto,
    PersonalDataInputDto
  >
  get copyWith =>
      _PersonalDataInputDtoCopyWithImpl<
        PersonalDataInputDto,
        PersonalDataInputDto
      >(this as PersonalDataInputDto, $identity, $identity);
  @override
  String toString() {
    return PersonalDataInputDtoMapper.ensureInitialized().stringifyValue(
      this as PersonalDataInputDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return PersonalDataInputDtoMapper.ensureInitialized().equalsValue(
      this as PersonalDataInputDto,
      other,
    );
  }

  @override
  int get hashCode {
    return PersonalDataInputDtoMapper.ensureInitialized().hashValue(
      this as PersonalDataInputDto,
    );
  }
}

extension PersonalDataInputDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, PersonalDataInputDto, $Out> {
  PersonalDataInputDtoCopyWith<$R, PersonalDataInputDto, $Out>
  get $asPersonalDataInputDto => $base.as(
    (v, t, t2) => _PersonalDataInputDtoCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class PersonalDataInputDtoCopyWith<
  $R,
  $In extends PersonalDataInputDto,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({String? fullName, int? monthlyIncome});
  PersonalDataInputDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _PersonalDataInputDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, PersonalDataInputDto, $Out>
    implements PersonalDataInputDtoCopyWith<$R, PersonalDataInputDto, $Out> {
  _PersonalDataInputDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<PersonalDataInputDto> $mapper =
      PersonalDataInputDtoMapper.ensureInitialized();
  @override
  $R call({String? fullName, int? monthlyIncome}) => $apply(
    FieldCopyWithData({
      if (fullName != null) #fullName: fullName,
      if (monthlyIncome != null) #monthlyIncome: monthlyIncome,
    }),
  );
  @override
  PersonalDataInputDto $make(CopyWithData data) => PersonalDataInputDto(
    fullName: data.get(#fullName, or: $value.fullName),
    monthlyIncome: data.get(#monthlyIncome, or: $value.monthlyIncome),
  );

  @override
  PersonalDataInputDtoCopyWith<$R2, PersonalDataInputDto, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _PersonalDataInputDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class PersonalDataErrorsDtoMapper
    extends ClassMapperBase<PersonalDataErrorsDto> {
  PersonalDataErrorsDtoMapper._();

  static PersonalDataErrorsDtoMapper? _instance;
  static PersonalDataErrorsDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = PersonalDataErrorsDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'PersonalDataErrorsDto';

  static String? _$fullName(PersonalDataErrorsDto v) => v.fullName;
  static const Field<PersonalDataErrorsDto, String> _f$fullName = Field(
    'fullName',
    _$fullName,
    opt: true,
  );
  static String? _$monthlyIncome(PersonalDataErrorsDto v) => v.monthlyIncome;
  static const Field<PersonalDataErrorsDto, String> _f$monthlyIncome = Field(
    'monthlyIncome',
    _$monthlyIncome,
    opt: true,
  );

  @override
  final MappableFields<PersonalDataErrorsDto> fields = const {
    #fullName: _f$fullName,
    #monthlyIncome: _f$monthlyIncome,
  };

  static PersonalDataErrorsDto _instantiate(DecodingData data) {
    return PersonalDataErrorsDto(
      fullName: data.dec(_f$fullName),
      monthlyIncome: data.dec(_f$monthlyIncome),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static PersonalDataErrorsDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<PersonalDataErrorsDto>(map);
  }

  static PersonalDataErrorsDto fromJson(String json) {
    return ensureInitialized().decodeJson<PersonalDataErrorsDto>(json);
  }
}

mixin PersonalDataErrorsDtoMappable {
  String toJson() {
    return PersonalDataErrorsDtoMapper.ensureInitialized()
        .encodeJson<PersonalDataErrorsDto>(this as PersonalDataErrorsDto);
  }

  Map<String, dynamic> toMap() {
    return PersonalDataErrorsDtoMapper.ensureInitialized()
        .encodeMap<PersonalDataErrorsDto>(this as PersonalDataErrorsDto);
  }

  PersonalDataErrorsDtoCopyWith<
    PersonalDataErrorsDto,
    PersonalDataErrorsDto,
    PersonalDataErrorsDto
  >
  get copyWith =>
      _PersonalDataErrorsDtoCopyWithImpl<
        PersonalDataErrorsDto,
        PersonalDataErrorsDto
      >(this as PersonalDataErrorsDto, $identity, $identity);
  @override
  String toString() {
    return PersonalDataErrorsDtoMapper.ensureInitialized().stringifyValue(
      this as PersonalDataErrorsDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return PersonalDataErrorsDtoMapper.ensureInitialized().equalsValue(
      this as PersonalDataErrorsDto,
      other,
    );
  }

  @override
  int get hashCode {
    return PersonalDataErrorsDtoMapper.ensureInitialized().hashValue(
      this as PersonalDataErrorsDto,
    );
  }
}

extension PersonalDataErrorsDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, PersonalDataErrorsDto, $Out> {
  PersonalDataErrorsDtoCopyWith<$R, PersonalDataErrorsDto, $Out>
  get $asPersonalDataErrorsDto => $base.as(
    (v, t, t2) => _PersonalDataErrorsDtoCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class PersonalDataErrorsDtoCopyWith<
  $R,
  $In extends PersonalDataErrorsDto,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({String? fullName, String? monthlyIncome});
  PersonalDataErrorsDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _PersonalDataErrorsDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, PersonalDataErrorsDto, $Out>
    implements PersonalDataErrorsDtoCopyWith<$R, PersonalDataErrorsDto, $Out> {
  _PersonalDataErrorsDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<PersonalDataErrorsDto> $mapper =
      PersonalDataErrorsDtoMapper.ensureInitialized();
  @override
  $R call({Object? fullName = $none, Object? monthlyIncome = $none}) => $apply(
    FieldCopyWithData({
      if (fullName != $none) #fullName: fullName,
      if (monthlyIncome != $none) #monthlyIncome: monthlyIncome,
    }),
  );
  @override
  PersonalDataErrorsDto $make(CopyWithData data) => PersonalDataErrorsDto(
    fullName: data.get(#fullName, or: $value.fullName),
    monthlyIncome: data.get(#monthlyIncome, or: $value.monthlyIncome),
  );

  @override
  PersonalDataErrorsDtoCopyWith<$R2, PersonalDataErrorsDto, $Out2>
  $chain<$R2, $Out2>(Then<$Out2, $R2> t) =>
      _PersonalDataErrorsDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class EmploymentInputDtoMapper extends ClassMapperBase<EmploymentInputDto> {
  EmploymentInputDtoMapper._();

  static EmploymentInputDtoMapper? _instance;
  static EmploymentInputDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = EmploymentInputDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'EmploymentInputDto';

  static String _$employer(EmploymentInputDto v) => v.employer;
  static const Field<EmploymentInputDto, String> _f$employer = Field(
    'employer',
    _$employer,
    opt: true,
    def: '',
  );
  static int _$yearsEmployed(EmploymentInputDto v) => v.yearsEmployed;
  static const Field<EmploymentInputDto, int> _f$yearsEmployed = Field(
    'yearsEmployed',
    _$yearsEmployed,
    opt: true,
    def: 0,
  );

  @override
  final MappableFields<EmploymentInputDto> fields = const {
    #employer: _f$employer,
    #yearsEmployed: _f$yearsEmployed,
  };

  static EmploymentInputDto _instantiate(DecodingData data) {
    return EmploymentInputDto(
      employer: data.dec(_f$employer),
      yearsEmployed: data.dec(_f$yearsEmployed),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static EmploymentInputDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<EmploymentInputDto>(map);
  }

  static EmploymentInputDto fromJson(String json) {
    return ensureInitialized().decodeJson<EmploymentInputDto>(json);
  }
}

mixin EmploymentInputDtoMappable {
  String toJson() {
    return EmploymentInputDtoMapper.ensureInitialized()
        .encodeJson<EmploymentInputDto>(this as EmploymentInputDto);
  }

  Map<String, dynamic> toMap() {
    return EmploymentInputDtoMapper.ensureInitialized()
        .encodeMap<EmploymentInputDto>(this as EmploymentInputDto);
  }

  EmploymentInputDtoCopyWith<
    EmploymentInputDto,
    EmploymentInputDto,
    EmploymentInputDto
  >
  get copyWith =>
      _EmploymentInputDtoCopyWithImpl<EmploymentInputDto, EmploymentInputDto>(
        this as EmploymentInputDto,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return EmploymentInputDtoMapper.ensureInitialized().stringifyValue(
      this as EmploymentInputDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return EmploymentInputDtoMapper.ensureInitialized().equalsValue(
      this as EmploymentInputDto,
      other,
    );
  }

  @override
  int get hashCode {
    return EmploymentInputDtoMapper.ensureInitialized().hashValue(
      this as EmploymentInputDto,
    );
  }
}

extension EmploymentInputDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, EmploymentInputDto, $Out> {
  EmploymentInputDtoCopyWith<$R, EmploymentInputDto, $Out>
  get $asEmploymentInputDto => $base.as(
    (v, t, t2) => _EmploymentInputDtoCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class EmploymentInputDtoCopyWith<
  $R,
  $In extends EmploymentInputDto,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({String? employer, int? yearsEmployed});
  EmploymentInputDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _EmploymentInputDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, EmploymentInputDto, $Out>
    implements EmploymentInputDtoCopyWith<$R, EmploymentInputDto, $Out> {
  _EmploymentInputDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<EmploymentInputDto> $mapper =
      EmploymentInputDtoMapper.ensureInitialized();
  @override
  $R call({String? employer, int? yearsEmployed}) => $apply(
    FieldCopyWithData({
      if (employer != null) #employer: employer,
      if (yearsEmployed != null) #yearsEmployed: yearsEmployed,
    }),
  );
  @override
  EmploymentInputDto $make(CopyWithData data) => EmploymentInputDto(
    employer: data.get(#employer, or: $value.employer),
    yearsEmployed: data.get(#yearsEmployed, or: $value.yearsEmployed),
  );

  @override
  EmploymentInputDtoCopyWith<$R2, EmploymentInputDto, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _EmploymentInputDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class EmploymentErrorDtoMapper extends ClassMapperBase<EmploymentErrorDto> {
  EmploymentErrorDtoMapper._();

  static EmploymentErrorDtoMapper? _instance;
  static EmploymentErrorDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = EmploymentErrorDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'EmploymentErrorDto';

  static String? _$employer(EmploymentErrorDto v) => v.employer;
  static const Field<EmploymentErrorDto, String> _f$employer = Field(
    'employer',
    _$employer,
    opt: true,
  );

  @override
  final MappableFields<EmploymentErrorDto> fields = const {
    #employer: _f$employer,
  };

  static EmploymentErrorDto _instantiate(DecodingData data) {
    return EmploymentErrorDto(employer: data.dec(_f$employer));
  }

  @override
  final Function instantiate = _instantiate;

  static EmploymentErrorDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<EmploymentErrorDto>(map);
  }

  static EmploymentErrorDto fromJson(String json) {
    return ensureInitialized().decodeJson<EmploymentErrorDto>(json);
  }
}

mixin EmploymentErrorDtoMappable {
  String toJson() {
    return EmploymentErrorDtoMapper.ensureInitialized()
        .encodeJson<EmploymentErrorDto>(this as EmploymentErrorDto);
  }

  Map<String, dynamic> toMap() {
    return EmploymentErrorDtoMapper.ensureInitialized()
        .encodeMap<EmploymentErrorDto>(this as EmploymentErrorDto);
  }

  EmploymentErrorDtoCopyWith<
    EmploymentErrorDto,
    EmploymentErrorDto,
    EmploymentErrorDto
  >
  get copyWith =>
      _EmploymentErrorDtoCopyWithImpl<EmploymentErrorDto, EmploymentErrorDto>(
        this as EmploymentErrorDto,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return EmploymentErrorDtoMapper.ensureInitialized().stringifyValue(
      this as EmploymentErrorDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return EmploymentErrorDtoMapper.ensureInitialized().equalsValue(
      this as EmploymentErrorDto,
      other,
    );
  }

  @override
  int get hashCode {
    return EmploymentErrorDtoMapper.ensureInitialized().hashValue(
      this as EmploymentErrorDto,
    );
  }
}

extension EmploymentErrorDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, EmploymentErrorDto, $Out> {
  EmploymentErrorDtoCopyWith<$R, EmploymentErrorDto, $Out>
  get $asEmploymentErrorDto => $base.as(
    (v, t, t2) => _EmploymentErrorDtoCopyWithImpl<$R, $Out>(v, t, t2),
  );
}

abstract class EmploymentErrorDtoCopyWith<
  $R,
  $In extends EmploymentErrorDto,
  $Out
>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({String? employer});
  EmploymentErrorDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _EmploymentErrorDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, EmploymentErrorDto, $Out>
    implements EmploymentErrorDtoCopyWith<$R, EmploymentErrorDto, $Out> {
  _EmploymentErrorDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<EmploymentErrorDto> $mapper =
      EmploymentErrorDtoMapper.ensureInitialized();
  @override
  $R call({Object? employer = $none}) =>
      $apply(FieldCopyWithData({if (employer != $none) #employer: employer}));
  @override
  EmploymentErrorDto $make(CopyWithData data) =>
      EmploymentErrorDto(employer: data.get(#employer, or: $value.employer));

  @override
  EmploymentErrorDtoCopyWith<$R2, EmploymentErrorDto, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _EmploymentErrorDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class TermsPayloadDtoMapper extends ClassMapperBase<TermsPayloadDto> {
  TermsPayloadDtoMapper._();

  static TermsPayloadDtoMapper? _instance;
  static TermsPayloadDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = TermsPayloadDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'TermsPayloadDto';

  static String _$cardName(TermsPayloadDto v) => v.cardName;
  static const Field<TermsPayloadDto, String> _f$cardName = Field(
    'cardName',
    _$cardName,
  );
  static int _$creditLimit(TermsPayloadDto v) => v.creditLimit;
  static const Field<TermsPayloadDto, int> _f$creditLimit = Field(
    'creditLimit',
    _$creditLimit,
  );
  static int _$monthlyFee(TermsPayloadDto v) => v.monthlyFee;
  static const Field<TermsPayloadDto, int> _f$monthlyFee = Field(
    'monthlyFee',
    _$monthlyFee,
  );

  @override
  final MappableFields<TermsPayloadDto> fields = const {
    #cardName: _f$cardName,
    #creditLimit: _f$creditLimit,
    #monthlyFee: _f$monthlyFee,
  };

  static TermsPayloadDto _instantiate(DecodingData data) {
    return TermsPayloadDto(
      cardName: data.dec(_f$cardName),
      creditLimit: data.dec(_f$creditLimit),
      monthlyFee: data.dec(_f$monthlyFee),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static TermsPayloadDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<TermsPayloadDto>(map);
  }

  static TermsPayloadDto fromJson(String json) {
    return ensureInitialized().decodeJson<TermsPayloadDto>(json);
  }
}

mixin TermsPayloadDtoMappable {
  String toJson() {
    return TermsPayloadDtoMapper.ensureInitialized()
        .encodeJson<TermsPayloadDto>(this as TermsPayloadDto);
  }

  Map<String, dynamic> toMap() {
    return TermsPayloadDtoMapper.ensureInitialized().encodeMap<TermsPayloadDto>(
      this as TermsPayloadDto,
    );
  }

  TermsPayloadDtoCopyWith<TermsPayloadDto, TermsPayloadDto, TermsPayloadDto>
  get copyWith =>
      _TermsPayloadDtoCopyWithImpl<TermsPayloadDto, TermsPayloadDto>(
        this as TermsPayloadDto,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return TermsPayloadDtoMapper.ensureInitialized().stringifyValue(
      this as TermsPayloadDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return TermsPayloadDtoMapper.ensureInitialized().equalsValue(
      this as TermsPayloadDto,
      other,
    );
  }

  @override
  int get hashCode {
    return TermsPayloadDtoMapper.ensureInitialized().hashValue(
      this as TermsPayloadDto,
    );
  }
}

extension TermsPayloadDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, TermsPayloadDto, $Out> {
  TermsPayloadDtoCopyWith<$R, TermsPayloadDto, $Out> get $asTermsPayloadDto =>
      $base.as((v, t, t2) => _TermsPayloadDtoCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class TermsPayloadDtoCopyWith<$R, $In extends TermsPayloadDto, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({String? cardName, int? creditLimit, int? monthlyFee});
  TermsPayloadDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _TermsPayloadDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, TermsPayloadDto, $Out>
    implements TermsPayloadDtoCopyWith<$R, TermsPayloadDto, $Out> {
  _TermsPayloadDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<TermsPayloadDto> $mapper =
      TermsPayloadDtoMapper.ensureInitialized();
  @override
  $R call({String? cardName, int? creditLimit, int? monthlyFee}) => $apply(
    FieldCopyWithData({
      if (cardName != null) #cardName: cardName,
      if (creditLimit != null) #creditLimit: creditLimit,
      if (monthlyFee != null) #monthlyFee: monthlyFee,
    }),
  );
  @override
  TermsPayloadDto $make(CopyWithData data) => TermsPayloadDto(
    cardName: data.get(#cardName, or: $value.cardName),
    creditLimit: data.get(#creditLimit, or: $value.creditLimit),
    monthlyFee: data.get(#monthlyFee, or: $value.monthlyFee),
  );

  @override
  TermsPayloadDtoCopyWith<$R2, TermsPayloadDto, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _TermsPayloadDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class TermsAcceptedDtoMapper extends ClassMapperBase<TermsAcceptedDto> {
  TermsAcceptedDtoMapper._();

  static TermsAcceptedDtoMapper? _instance;
  static TermsAcceptedDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = TermsAcceptedDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'TermsAcceptedDto';

  static bool _$accepted(TermsAcceptedDto v) => v.accepted;
  static const Field<TermsAcceptedDto, bool> _f$accepted = Field(
    'accepted',
    _$accepted,
    opt: true,
    def: false,
  );

  @override
  final MappableFields<TermsAcceptedDto> fields = const {
    #accepted: _f$accepted,
  };

  static TermsAcceptedDto _instantiate(DecodingData data) {
    return TermsAcceptedDto(accepted: data.dec(_f$accepted));
  }

  @override
  final Function instantiate = _instantiate;

  static TermsAcceptedDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<TermsAcceptedDto>(map);
  }

  static TermsAcceptedDto fromJson(String json) {
    return ensureInitialized().decodeJson<TermsAcceptedDto>(json);
  }
}

mixin TermsAcceptedDtoMappable {
  String toJson() {
    return TermsAcceptedDtoMapper.ensureInitialized()
        .encodeJson<TermsAcceptedDto>(this as TermsAcceptedDto);
  }

  Map<String, dynamic> toMap() {
    return TermsAcceptedDtoMapper.ensureInitialized()
        .encodeMap<TermsAcceptedDto>(this as TermsAcceptedDto);
  }

  TermsAcceptedDtoCopyWith<TermsAcceptedDto, TermsAcceptedDto, TermsAcceptedDto>
  get copyWith =>
      _TermsAcceptedDtoCopyWithImpl<TermsAcceptedDto, TermsAcceptedDto>(
        this as TermsAcceptedDto,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return TermsAcceptedDtoMapper.ensureInitialized().stringifyValue(
      this as TermsAcceptedDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return TermsAcceptedDtoMapper.ensureInitialized().equalsValue(
      this as TermsAcceptedDto,
      other,
    );
  }

  @override
  int get hashCode {
    return TermsAcceptedDtoMapper.ensureInitialized().hashValue(
      this as TermsAcceptedDto,
    );
  }
}

extension TermsAcceptedDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, TermsAcceptedDto, $Out> {
  TermsAcceptedDtoCopyWith<$R, TermsAcceptedDto, $Out>
  get $asTermsAcceptedDto =>
      $base.as((v, t, t2) => _TermsAcceptedDtoCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class TermsAcceptedDtoCopyWith<$R, $In extends TermsAcceptedDto, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({bool? accepted});
  TermsAcceptedDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _TermsAcceptedDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, TermsAcceptedDto, $Out>
    implements TermsAcceptedDtoCopyWith<$R, TermsAcceptedDto, $Out> {
  _TermsAcceptedDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<TermsAcceptedDto> $mapper =
      TermsAcceptedDtoMapper.ensureInitialized();
  @override
  $R call({bool? accepted}) =>
      $apply(FieldCopyWithData({if (accepted != null) #accepted: accepted}));
  @override
  TermsAcceptedDto $make(CopyWithData data) =>
      TermsAcceptedDto(accepted: data.get(#accepted, or: $value.accepted));

  @override
  TermsAcceptedDtoCopyWith<$R2, TermsAcceptedDto, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _TermsAcceptedDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class DecisionDtoMapper extends ClassMapperBase<DecisionDto> {
  DecisionDtoMapper._();

  static DecisionDtoMapper? _instance;
  static DecisionDtoMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = DecisionDtoMapper._());
    }
    return _instance!;
  }

  @override
  final String id = 'DecisionDto';

  static bool _$approved(DecisionDto v) => v.approved;
  static const Field<DecisionDto, bool> _f$approved = Field(
    'approved',
    _$approved,
  );
  static int? _$creditLimit(DecisionDto v) => v.creditLimit;
  static const Field<DecisionDto, int> _f$creditLimit = Field(
    'creditLimit',
    _$creditLimit,
    opt: true,
  );
  static String? _$reason(DecisionDto v) => v.reason;
  static const Field<DecisionDto, String> _f$reason = Field(
    'reason',
    _$reason,
    opt: true,
  );

  @override
  final MappableFields<DecisionDto> fields = const {
    #approved: _f$approved,
    #creditLimit: _f$creditLimit,
    #reason: _f$reason,
  };

  static DecisionDto _instantiate(DecodingData data) {
    return DecisionDto(
      approved: data.dec(_f$approved),
      creditLimit: data.dec(_f$creditLimit),
      reason: data.dec(_f$reason),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static DecisionDto fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<DecisionDto>(map);
  }

  static DecisionDto fromJson(String json) {
    return ensureInitialized().decodeJson<DecisionDto>(json);
  }
}

mixin DecisionDtoMappable {
  String toJson() {
    return DecisionDtoMapper.ensureInitialized().encodeJson<DecisionDto>(
      this as DecisionDto,
    );
  }

  Map<String, dynamic> toMap() {
    return DecisionDtoMapper.ensureInitialized().encodeMap<DecisionDto>(
      this as DecisionDto,
    );
  }

  DecisionDtoCopyWith<DecisionDto, DecisionDto, DecisionDto> get copyWith =>
      _DecisionDtoCopyWithImpl<DecisionDto, DecisionDto>(
        this as DecisionDto,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return DecisionDtoMapper.ensureInitialized().stringifyValue(
      this as DecisionDto,
    );
  }

  @override
  bool operator ==(Object other) {
    return DecisionDtoMapper.ensureInitialized().equalsValue(
      this as DecisionDto,
      other,
    );
  }

  @override
  int get hashCode {
    return DecisionDtoMapper.ensureInitialized().hashValue(this as DecisionDto);
  }
}

extension DecisionDtoValueCopy<$R, $Out>
    on ObjectCopyWith<$R, DecisionDto, $Out> {
  DecisionDtoCopyWith<$R, DecisionDto, $Out> get $asDecisionDto =>
      $base.as((v, t, t2) => _DecisionDtoCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class DecisionDtoCopyWith<$R, $In extends DecisionDto, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({bool? approved, int? creditLimit, String? reason});
  DecisionDtoCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _DecisionDtoCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, DecisionDto, $Out>
    implements DecisionDtoCopyWith<$R, DecisionDto, $Out> {
  _DecisionDtoCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<DecisionDto> $mapper =
      DecisionDtoMapper.ensureInitialized();
  @override
  $R call({
    bool? approved,
    Object? creditLimit = $none,
    Object? reason = $none,
  }) => $apply(
    FieldCopyWithData({
      if (approved != null) #approved: approved,
      if (creditLimit != $none) #creditLimit: creditLimit,
      if (reason != $none) #reason: reason,
    }),
  );
  @override
  DecisionDto $make(CopyWithData data) => DecisionDto(
    approved: data.get(#approved, or: $value.approved),
    creditLimit: data.get(#creditLimit, or: $value.creditLimit),
    reason: data.get(#reason, or: $value.reason),
  );

  @override
  DecisionDtoCopyWith<$R2, DecisionDto, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _DecisionDtoCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

