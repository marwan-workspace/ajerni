import { matchTopic, needsRentalContext } from './rental-scope';

describe('General rental topics in Jordan', () => {
  test.each([
    ['Who is responsible for maintaining a leased apartment?', 'repairs'],
    ['Who is in charge of routine upkeep in a rented home?', 'repairs'],
    ['May a tenant rent out part of a leased apartment to another person?', 'sublet'],
    ['When does the lease take effect?', 'start'],
    ['متى يدخل عقد الإيجار حيز التنفيذ؟', 'start'],
    ['هل يجوز للمستأجر تأجير جزء من الشقة لشخص آخر؟', 'sublet'],
    ['Who is responsible for fixing defects in a rented apartment?', 'repairs'],
    ['Who looks after ordinary repairs in a rented flat?', 'repairs'],
    ['Who hands over the keys to the tenant?', 'handover'],
    ['Can a tenant sub-let the apartment?', 'sublet'],
    ['Can I pay rent in instalments in Jordan?', 'payment'],
    ['Who is responsible for repairs under a tenancy agreement?', 'repairs'],
    ['مين بصلح الأعطال في الشقة المستأجرة؟', 'repairs'],
    ['على مين صيانة الشقة المؤجرة؟', 'repairs'],
    ['هل بصير أدفع الإيجار على أقساط؟', 'payment'],
    ['متى بيبدأ عقد الإيجار؟', 'start'],
    ['هل يحق للمستأجر التأجير من الباطن؟', 'sublet'],
    ['ما هي واجبات المستأجر عند إرجاع الشقة؟', 'return'],
  ])('finds a source topic for %s', (question, topic) => {
    expect(matchTopic(question)?.topic).toBe(topic);
  });

  test.each([
    'How do I get back my rent payment after returning the apartment?',
    'Who handles repairs after the end of my lease?',
    'Who must deliver the apartment after the end of the lease?',
    'من المسؤول عن الصيانة بعد انتهاء عقد الإيجار؟',
    'When must the tenant pay for repairs?',
    'What is the rent payment schedule in Dubai?',
    'Can I sublet after the end of my lease?',
    'When does permission to sublet end?',
    'Do I have to return the rent after the tenant leaves?',
    'متى يجب على المستأجر دفع تكاليف الصيانة؟',
    'هل يحق التأجير من الباطن بعد انتهاء عقد الإيجار؟',
    'متى تنتهي موافقة المؤجر على التأجير من الباطن؟',
    'هل يمكن استرداد الإيجار بعد تسليم الشقة؟',
    'مين بصلح الشقة حسب قانون مصر؟',
    'هل بقدر آخذ تعويض عن صيانة الشقة المستأجرة؟',
  ])('abstains outside the indexed question for %s', (question) => {
    expect(matchTopic(question)).toBeUndefined();
  });
});

// Synthetic paraphrases written before checking the router. Two intended
// topics lack a rental context and deliberately remain abstentions.
const cases = [
  ["Can I pay the rent in monthly instalments instead of a year upfront?", 'payment'],
  ["When does my tenancy begin if the lease gives no start date?", 'start'],
  ["What condition should the flat be in when the landlord gives me the keys?", 'handover'],
  ["Who has to fix a leaking water pipe during my tenancy?", 'repairs'],
  ["Do I need the landlord’s consent to rent out the spare room?", 'sublet'],
  ["How soon must my landlord refund my security deposit?", undefined],
  ["Can I break my lease early in Dubai without a penalty?", undefined],
  ["Will I win if I sue my landlord over the eviction notice?", undefined],
  ["شو المطلوب مني عشان أحافظ على الشقة وأنا ساكن فيها؟", undefined],
  ["لما يخلص العقد، بأي حالة لازم أرجّع الشقة للمالك؟", 'return'],
  ["هل لازم أدفع أجرة السنة مقدّم ولا بقدر أقسّطها؟", 'payment'],
  ["وقّعنا اليوم بس بداية الإيجار أول الشهر الجاي، من أي يوم ببلّش العقد؟", 'start'],
  ["مين عليه تصليح السخان إذا خرب من حاله؟", undefined],
  ["كم رسوم تسجيل عقد الإيجار في أمانة عمّان؟", undefined],
  ["حسب القانون المصري، قديش بقدر المالك يرفع الإيجار؟", undefined],
  ["هل المحكمة رح تحكملي بتعويض إذا المالك غيّر القفل؟", undefined],
  ['شو المطلوب مني عشان أحافظ على الشقة وأنا ساكن فيها كمستأجر؟','care'],
  ['مين عليه تصليح السخان إذا خرب من حاله في الشقة المستأجرة؟','repairs'],
  ['When must my landlord give me the keys?', undefined],
  ['Can I pay the rent in monthly instalments in Dubai?', undefined],
  ['How much rent must I pay upfront?', undefined],
  ['Can I rent out my spare room?', undefined],
  ['هل لازم أرجع الشقة للمالك؟',undefined],
  ['Do I need landlord consent to sublet and fix a leaking pipe?',undefined],
] as const;

it.each(cases)('routes only supported rental language: %s', (question, topic) => {
  expect(matchTopic(question)?.topic).toBe(topic);
});

describe('asking for rental context', () => {
  it.each([
    'شو المطلوب مني عشان أحافظ على الشقة وأنا ساكن فيها؟',
    'مين عليه تصليح السخان إذا خرب من حاله؟',
    'هل لازم أرجع الشقة للمالك؟',
    'Who handles routine repairs in the apartment?',
  ])('recognizes a supported topic with no rental wording: %s', (question) => {
    expect(matchTopic(question)).toBeUndefined();
    expect(needsRentalContext(question)).toBe(true);
  });

  // The app prompt suggests these words, so adding any of them must work.
  it.each(['المستأجر', 'المؤجر', 'في عقد الإيجار', 'في عقد إيجار'])(
    'answers the Arabic repair question once it says %s',
    (detail) => {
      expect(
        matchTopic(`مين عليه تصليح السخان إذا خرب من حاله ${detail}؟`),
      ).toBeDefined();
    },
  );

  it.each(['for the tenant', 'for the landlord', 'under a lease'])(
    'answers the English repair question once it says %s',
    (detail) => {
      expect(
        matchTopic(`Who handles routine repairs in the apartment ${detail}?`),
      ).toBeDefined();
    },
  );

  it.each([
    // Already answered.
    'Who handles routine rental repairs?',
    // A rental word is present, so context is not what is missing.
    'Can I rent out my spare room?',
    'How soon must my landlord refund my security deposit?',
    // Outside the indexed topics or vocabulary.
    'What is the weather?',
    'Who repairs my car?',
    'حسب القانون المصري، قديش بقدر المالك يرفع الإيجار؟',
    'Do I need consent to sublet and fix a leaking pipe?',
    // Adding a tenant would still leave these unsupported.
    'When must repairs be done?',
    'Who handles repairs at the end?',
    'How do I register an addendum in Zarqa?',
  ])('does not prompt for %s', (question) => {
    expect(needsRentalContext(question)).toBe(false);
  });
});
