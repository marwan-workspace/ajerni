import type { Topic } from './rental-sources';

function normalize(v: string) {
  return v
    .normalize('NFKC')
    .toLowerCase()
    .replace(/\b(landlord|tenant|owner)['’]s\b/gu, '$1')
    .replace(/\b(tenant|renter|landlord)s\b/gu, '$1')
    .replace(/\u0640|[\u064b-\u065f]|\u0670/gu, '')
    .replace(/[إأآٱ]/gu, 'ا')
    .replace(/ى/gu, 'ي')
    .replace(/ة/gu, 'ه')
    .replace(/[?؟.,،!]/gu, ' ')
    .trim()
    .replace(/ +/g, ' ')
    .replace(/\bleased (?=apartment\b|home\b|flat\b|property\b)/gu, 'rented ')
    .replace(/\bin charge of (?=(?:(?:ordinary|routine) )?(?:upkeep|maintenance|repairs)\b)/gu, 'responsible for ')
    .replace(/\blease take effect\b/gu, 'lease start')
    .replace(/\brent out (part of )?((?:a |the )?(?:rented )?(?:apartment|home|flat)) to another person\b/gu, 'sublet $1$2')
    .replace(/\btenancy\b/gu, 'lease')
    .replace(/\bupfront\b/gu, 'advance')
    .replace(/\bgives no start date\b/gu, 'without start date')
    .replace(/^what condition (.+) when (?:the )?(landlord|lessor) gives (?:me|us|the tenant) the keys$/u, 'what condition $1 at handover by $2')
    .replace(/\b(landlord|lessor) gives (?:me|us|the tenant) the keys\b/gu, '$1 deliver keys')
    .replace(/\bleaking (?:water )?pipe\b/gu, 'defect')
    .replace(/\bbroken (?:water )?heater\b/gu, 'defect')
    .replace(/\b(landlord|lessor) (consent|permission) to rent out (?:a|my|the) (?:spare )?room\b/gu, '$1 $2 to sublet part of the property')
    .replace(/(^| )اجره(?= |$)/gu, '$1الاجره')
    .replace(/(^| )كمستاجر(?= |$)/gu, '$1المستاجر')
    .replace(/(^| )اقسطها(?= |$)/gu, '$1تقسيط')
    .replace(/(^| )احافظ(?= |$)/gu, '$1المحافظه')
    .replace(/(^| )ارجع(?= |$)/gu, '$1ارجاع')
    .replace(/(^| )ب(الشقه|البيت|المنزل|العقار)(?= |$)/gu, '$1في $2')
    .replace(/(^| )ان (يحافظ|يؤجر)(?= |$)/gu, '$1$2')
    .replace(/يدخل عقد الايجار حيز التنفيذ/gu, 'يبدا عقد الايجار')
    .replace(/تاجير (جزء من )?الشقه لشخص اخر/gu, 'تاجير $1الشقه للغير')
    .replace(/\bsub-let(ting)?\b/gu, 'sublet$1')
    .replace(/\btenancy agreement\b/gu, 'rental agreement')
    .replace(/\bhands? over (?=(?:the )?(?:keys|apartment|property)\b)/gu, 'deliver ')
    .replace(/\blooks? after (?=(?:(?:the|ordinary|routine) )*(?:repairs?|maintenance)\b)/gu, 'handles ')
    .replace(
      /\btakes? care of (?=(?:the )?(?:repairs?|maintenance)\b)/gu,
      'handles ',
    )
    .replace(/\btakes? (?:reasonable )?care of\b/gu, 'care for')
    .replace(/\b(landlord|lessor) hand over\b/gu, '$1 deliver');
}

function words(text: string) {
  return new Set(normalize(text).split(' '));
}

// A single recognized subject AND a rental context are mandatory. All other
// words must belong to a bounded vocabulary. Unknown content fails closed.
const rental = words(
  'landlord lessor renter tenant rent rental rented renting lease sublet subletting sublease subleasing subleases ' +
    'للمستأجر المستأجر المستأجرة المؤجرة المؤجر للمؤجر المأجور إيجار الإيجار إيجاري للإيجار بالإيجار الأجرة الباطن بالباطن',
);
const context = words(
  'a an at as is in on of the to for and by who what when which does do how must may can should are be has have i my it we about need required without with from permission consent rules rule terms obligations duties responsible responsibility responsibilities under allowed needs get his her their us behalf jordanian jordan law civil code owner agreement contract apartment property home house flat during after before end state condition part whole all ' +
    'residential where appear identifiers form online portal routine pays pay handles ordinary minor major damaged payment payments scheduled paid term date agreed dates provide hand keys move protect look looking give back ending expiry amman greater municipality authorization proof documents non needed download reference ' +
    'يتم ما من متى أين كيف هل هو هي على عن في الى وفي عند بعد قبل يجب يجوز يسمح يحق يمكن دون بدون مع حسب وفق وفقا قانون القانون الاردن الاردني الاردنية المدني المالك صاحب يتطلب تحتاج يحتاج عقدا عاتق مسؤول مسؤولية المسؤول يتحمل تقع شروط حكم المطلوب واجب واجبات موافقة اذن عقد العقد لعقد بدل العقار المأجور البيت شقة الشقة المنزل او جزء منه انتهاء نهاية ' +
    'العادية المعتادة تكلفة تكاليف يدفع دفع ادفع تدفع تسديد تسدد تاريخ مدة حالة بحالة تأجير التأجير أؤجر ااجر يؤجر عمان امانة الامانة تفويض غير مالك مستندات وثائق الاوراق المطلوبة رمز تحميل تنزيل بنموذج نموذج سكني بعمان عليه وين بيانات الظاهرة مين شو لازم بقدر بصير علي بأي',
);
const anchors: Record<Topic, Set<string>> = {
  repairs: words(
    'repair repairs fixing maintenance maintains maintaining upkeep fixes fix defects defect صيانة الصيانة اصلاح الإصلاح اصلاحات الإصلاحات تصليحات التصليحات تصليح التصليح خلل الخلل عيوب العيوب يصلح بصلح اعطال الأعطال',
  ),
  payment: words(
    'advance deferred instalments installments instalment installment schedule timing مقدما مقدم تقسيط اقساط الاقساط بالتقسيط دفعات مواعيد تأجيل',
  ),
  start: words(
    'starts start begins begin commence commences commencement بداية بدء يبدأ تبدأ يسري سريان ببلش بيبدأ',
  ),
  handover: words(
    'handover delivery delivered deliver تسليم يسلم تسلم استلام التسليم',
  ),
  care: words('care neglect misuse عناية العناية المحافظة يحافظ اهمال تقصير'),
  return: words('returned return رد يرد اعادة يعيد يرجع ارجاع'),
  sublet: words(
    'sublet subletting sublease subleasing subleases للغير للآخرين لغيري الباطن بالباطن',
  ),
  portal: words('portal form بنموذج نموذج'),
  registration: words(
    'registration register registering registered بسجل التسجيل تسجيل لتسجيل اسجل توثيق',
  ),
  addendum: words('addendum annex ملحق الملحق'),
  certificate: words('qr certificate شهادة الشهادة'),
};
const phrasing: Partial<Record<Topic, Set<string>>> = {
  payment: words('monthly instead year السنة ولا'),
  start: words('if وقعنا اليوم بس أول الشهر الجاي أي يوم'),
  care: words('مني عشان وأنا ساكن فيها'),
  repairs: words('السخان إذا خرب حاله'),
  return: words('لما يخلص للمالك'),
};
const allowed = new Set([
  ...rental,
  ...context,
  ...Object.values(anchors).flatMap((set) => [...set]),
]);
export type Query = {
  topic: Topic;
  focus: 'ordinary upkeep' | 'defects affecting use' | 'general overview';
};

export function matchTopic(question: string): Query | undefined {
  if (/[\p{Cc}\p{Cf}]/u.test(question)) return;
  // Preserve the distinction between عُمان and عمّان before removing vowels.
  if (
    /ع\p{M}*\u064f\p{M}*م\p{M}*ا\p{M}*ن/u.test(
      question.normalize('NFKC').replace(/\u0640/gu, ''),
    )
  )
    return;
  const normalized = normalize(question);
  const tokens = [...new Set(normalized.split(' '))];
  const includes = (r: RegExp) => tokens.some((w) => r.test(w));
  const hits = (Object.keys(anchors) as Topic[]).filter((t) =>
    tokens.some((w) => anchors[t].has(w)),
  );
  const municipal = hits.includes('registration');
  if (municipal && !includes(/^(amman|عمان|بعمان)$/)) return;
  const topics = hits.filter(
    (t) =>
      !(
        t === 'registration' &&
        hits.some(
          (x) => x === 'certificate' || x === 'addendum' || x === 'portal',
        )
      ),
  );
  if (topics.length !== 1) return;
  const topic = topics[0];
  // Allow a choice of parties only in a repair question. Check every
  // occurrence before deduplication so a second "or" cannot slip through.
  const vocabulary =
    topic === 'repairs'
      ? normalized
          .replace(
            /\b(landlord|tenant) or (?:the )?(tenant|landlord)\b/gu,
            '$1 $2',
          )
          .replace(
            /(^| )(المالك|المؤجر|المستاجر) (?:ام|ولا) (المالك|المؤجر|المستاجر)(?= |$)/gu,
            '$1$2 $3',
          )
          .split(' ')
      : tokens;
  if (vocabulary.some((w) => !allowed.has(w) && !phrasing[topic]?.has(w)))
    return;
  const contractReturn = topic === 'return' && tokens.includes('العقد') && tokens.includes('للمالك') && tokens.includes('يخلص');
  if (!contractReturn && !tokens.some((w) => rental.has(w))) return;
  // These passages cover current leases and do not establish deadlines.
  if (
    (topic === 'handover' || topic === 'repairs' || topic === 'sublet') &&
    includes(/^(before|after|end|ending|expiry|قبل|بعد|انتهاء|نهايه|when|date|dates|متي|موعد|تاريخ)$/u)
  )
    return;
  // Mentioning an apartment does not turn a rent refund into a property return.
  if (
    topic === 'return' &&
    (includes(/^(الاجره|payments?|paid)$/u) ||
      /\brent (?:be )?returned\b/u.test(normalized) ||
      /(?:^| )(?:return(?:ed)? (?:(?:the|my) )?rent|(?:رد|يرد|اعاده|يعيد|يرجع|ارجاع) (?:بدل )?(?:الايجار|ايجار|ايجاري))(?: |$)/u.test(
        normalized,
      ))
  )
    return;
  if (
    !municipal &&
    (topic === 'addendum' || topic === 'certificate' || topic === 'portal')
  )
    return;
  if (topic === 'registration' && !includes(/^(non|authorization|غير|تفويض)$/))
    return { topic: 'portal', focus: 'general overview' };
  // A question about the first payment needs evidence on the payment
  // date. The cited commencement passage only addresses the lease term.
  if (
    topic === 'start' &&
    (!includes(/^(lease|term|contract|agreement|عقد|العقد|مده)$/) ||
      includes(/^(pay|paid|payments?|دفع|ادفع|يدفع|تدفع|تسديد|تسدد|الاجره)$/))
  )
    return;
  if (topic === 'payment' && !includes(/^(rent|الاجره|الايجار|ايجار)$/)) return;
  if (
    topic === 'return' &&
    !includes(
      /^(apartment|property|home|house|flat|العقار|الشقه|المنزل|البيت|الماجور)$/,
    )
  )
    return;
  const focus = includes(/^(ordinary|routine|minor|العاديه|المعتاده)$/)
    ? 'ordinary upkeep'
    : includes(/^(major|defects?|اعطال|الاعطال|الخلل|العيوب|عيوب|خلل)$/)
      ? 'defects affecting use'
      : 'general overview';
  return { topic, focus };
}

/**
 * True when one supported topic was recognized and only the rental context is
 * missing, so the person can be asked to add it. Every other scope rule must
 * still pass once a tenant is mentioned. This never selects a source.
 */
export function needsRentalContext(question: string): boolean {
  if (matchTopic(question)) return false;
  if ([...words(question)].some((word) => rental.has(word))) return false;
  return ['tenant', 'المستأجر'].some(
    (party) => matchTopic(`${question} ${party}`) !== undefined,
  );
}
