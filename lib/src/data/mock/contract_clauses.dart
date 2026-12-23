import '../models/deal.dart';

/// A single numbered clause of the lease, with bilingual title and body.
/// Content is a realistic *generic* residential tenancy template for the
/// example — not drafted or reviewed by a lawyer, and not tied to any specific
/// jurisdiction's statute. It exists so the review screen and the exported
/// PDF show real contract language instead of a one-line stand-in.
class ContractClause {
  final String titleEn;
  final String titleAr;
  final String bodyEn;
  final String bodyAr;
  const ContractClause({required this.titleEn, required this.titleAr, required this.bodyEn, required this.bodyAr});
}

String _d(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// Builds the six lease clauses for [deal], with the listing's and
/// tenant's real details interpolated into the boilerplate.
List<ContractClause> buildContractClauses(Deal deal) {
  final listing = deal.listing;
  final rent = deal.agreedRent;
  final payment = listing.paymentScheduleKey == 'quarterly' ? 'quarterly, in advance' : 'monthly, in advance, on the 1st of each month';
  final paymentAr = listing.paymentScheduleKey == 'quarterly' ? 'ربع سنوي، مقدّماً' : 'شهري، مقدّماً، في الأول من كل شهر';
  final utilitiesPayer = listing.utilitiesKey == 'tenant' ? 'the Tenant' : 'the Landlord';
  final utilitiesPayerAr = listing.utilitiesKey == 'tenant' ? 'المستأجر' : 'المالك';

  return [
    ContractClause(
      titleEn: '1. Parties and Property',
      titleAr: '1. الأطراف والعقار',
      bodyEn: 'This Residential Lease Agreement ("Agreement") is made and entered into between ${listing.ownerName} ("the Landlord") and ${deal.tenantName} ("the Tenant"), collectively "the Parties", for the lease of the residential unit located in ${listing.areaEn}, ${listing.cityEn} (the "Property"), comprising ${listing.beds} bedroom(s) and ${listing.baths} bathroom(s) across approximately ${listing.areaSqm} square meters. The Landlord represents and warrants that they hold valid and unencumbered legal title to the Property, or are otherwise duly authorized to let it, and that the Property is handed over to the Tenant in good, habitable condition, free of material defects, as of the move-in date set out below.',
      bodyAr: 'يُعقد هذا عقد إيجار سكني ("العقد") بين ${listing.ownerName} ("المالك") و ${deal.tenantName} ("المستأجر")، ويُشار إليهما معاً بـ "الطرفين"، لإيجار الوحدة السكنية الواقعة في ${listing.areaAr}، ${listing.cityAr} ("العقار")، والمكوّنة من ${listing.beds} غرفة/غرف نوم و ${listing.baths} حمام/حمامات، بمساحة إجمالية تقارب ${listing.areaSqm} متراً مربعاً. يقرّ المالك ويضمن أنه يملك سند ملكية قانونياً صحيحاً وخالياً من أي رهن للعقار، أو أنه مُفوّض قانونياً بتأجيره، وأن العقار يُسلَّم للمستأجر بحالة جيدة وصالحة للسكن وخالية من أي عيوب جوهرية بتاريخ الانتقال المحدد أدناه.',
    ),
    ContractClause(
      titleEn: '2. Rent and Payment',
      titleAr: '2. الإيجار والدفع',
      bodyEn: 'The Tenant shall pay the Landlord a rent of $rent JOD (Jordanian Dinars) per month, payable $payment, for a lease term of ${deal.leaseDurationMonths} months commencing on ${_d(deal.leaseStart)} and ending on ${_d(deal.leaseEnd)}. Payment shall be made by bank transfer or another method agreed in writing between the Parties. A payment is considered late if not received within five (5) days of its due date, after which the Landlord may apply a late fee as separately agreed, without prejudice to any other remedy available under this Agreement.',
      bodyAr: 'يدفع المستأجر للمالك إيجاراً شهرياً وقدره $rent دينار أردني، يُسدَّد بشكل $paymentAr، لمدة إيجار إجمالية تبلغ ${deal.leaseDurationMonths} شهراً، تبدأ من ${_d(deal.leaseStart)} وتنتهي في ${_d(deal.leaseEnd)}. يتم الدفع بالتحويل البنكي أو بأي وسيلة أخرى يتفق عليها الطرفان كتابياً. يُعتبر الدفع متأخراً إذا لم يُستلم خلال خمسة (5) أيام من تاريخ استحقاقه، وللمالك في هذه الحالة تطبيق رسم تأخير يُتفق عليه بشكل منفصل، دون إخلال بأي حق آخر يمنحه هذا العقد.',
    ),
    ContractClause(
      titleEn: '3. Utilities and Meter Readings',
      titleAr: '3. الفواتير وقراءات العدادات',
      bodyEn: 'From the move-in date, water and electricity charges for the Property shall be paid by $utilitiesPayer. The Landlord confirms that all utility accounts are settled and free of arrears up to the move-in date. Both Parties shall record and sign off on the water and electricity meter readings at the time of handover, and these readings shall serve as the baseline for all billing going forward. Any dispute over charges incurred before the recorded handover readings remains the Landlord\'s responsibility.',
      bodyAr: 'ابتداءً من تاريخ الانتقال، تكون فواتير الماء والكهرباء للعقار على عاتق $utilitiesPayerAr. يؤكد المالك أن جميع حسابات الفواتير مسدّدة وخالية من أي متأخرات حتى تاريخ الانتقال. يقوم الطرفان بتسجيل والتوقيع على قراءات عدادات الماء والكهرباء عند التسليم، وتُعتمد هذه القراءات كنقطة أساس لجميع الفواتير اللاحقة. أي نزاع على فواتير تخص فترة ما قبل قراءات التسليم المسجّلة يبقى مسؤولية المالك.',
    ),
    ContractClause(
      titleEn: '4. Maintenance and Repairs',
      titleAr: '4. الصيانة والإصلاحات',
      bodyEn: 'The Landlord is responsible for maintaining the Property\'s structure, plumbing, electrical wiring, and any appliances supplied with the unit in good working order, except where damage results from the Tenant\'s misuse or negligence. The Tenant shall keep the Property in a clean and reasonable condition and shall promptly notify the Landlord of any defect or needed repair. The Landlord shall address reported issues within a reasonable time, and emergency repairs affecting habitability (such as a water leak or loss of electricity) shall be addressed as soon as practicable.',
      bodyAr: 'يتحمّل المالك مسؤولية صيانة البنية الإنشائية للعقار وأنابيب المياه والتمديدات الكهربائية وأي أجهزة مرفقة مع الوحدة والحفاظ عليها بحالة تشغيل جيدة، إلا في حال كان العطل ناتجاً عن سوء استخدام أو إهمال من المستأجر. يلتزم المستأجر بالحفاظ على العقار بحالة نظيفة ومعقولة وبإخطار المالك فوراً عن أي عطل أو إصلاح مطلوب. يتعهد المالك بمعالجة الأعطال المُبلَّغ عنها خلال فترة معقولة، على أن تُعالَج الأعطال الطارئة المؤثرة على صلاحية السكن (مثل تسرّب المياه أو انقطاع الكهرباء) في أسرع وقت ممكن.',
    ),
    ContractClause(
      titleEn: '5. Ending and Renewing',
      titleAr: '5. الإنهاء والتجديد',
      bodyEn: 'This Agreement ends automatically on ${_d(deal.leaseEnd)} unless renewed in writing by both Parties. The Landlord shall send renewal or non-renewal notices to the Tenant 90 and 30 days before the lease end date. Either Party may terminate this Agreement early only by mutual written consent, or for a material breach that remains uncured 14 days after written notice. Upon ending the tenancy, the Tenant shall return the Property in the condition recorded at handover, ordinary wear and tear excepted.',
      bodyAr: 'ينتهي هذا العقد تلقائياً بتاريخ ${_d(deal.leaseEnd)} إلا إذا تم تجديده كتابياً من الطرفين. يلتزم المالك بإرسال إشعارات التجديد أو عدم التجديد للمستأجر قبل 90 يوماً و30 يوماً من تاريخ انتهاء العقد. لا يجوز لأي من الطرفين إنهاء هذا العقد قبل موعده إلا بموافقة خطية متبادلة، أو في حال وجود مخالفة جوهرية لم تُعالَج خلال 14 يوماً من إشعار خطي بها. عند انتهاء الإيجار، يلتزم المستأجر بإعادة العقار بالحالة المسجّلة عند التسليم، باستثناء الاستهلاك والتلف الناتج عن الاستخدام العادي.',
    ),
    ContractClause(
      titleEn: '6. Governing Law and Disputes',
      titleAr: '6. القانون المعمول به والنزاعات',
      bodyEn: 'This Agreement is governed by the laws of the Hashemite Kingdom of Jordan applicable to residential tenancies. The Parties shall first attempt to resolve any dispute arising from this Agreement amicably through direct negotiation. If unresolved within a reasonable period, either Party may refer the dispute to the competent courts of Amman, Jordan. This document, together with its electronic signatures and recorded fingerprint, constitutes the entire agreement between the Parties and supersedes any prior oral or written understanding regarding the Property.',
      bodyAr: 'يخضع هذا العقد لقوانين المملكة الأردنية الهاشمية المعمول بها على عقود الإيجار السكني. يلتزم الطرفان أولاً بمحاولة حل أي نزاع ينشأ عن هذا العقد بالطرق الودية عبر التفاوض المباشر. وفي حال عدم التوصل إلى حل خلال فترة معقولة، يجوز لأي من الطرفين إحالة النزاع إلى المحاكم المختصة في عمّان، الأردن. يشكّل هذا المستند، مع التوقيعين الإلكترونيين وبصمة العقد المسجّلة، الاتفاق الكامل بين الطرفين، ويحل محل أي تفاهم شفهي أو خطي سابق يتعلق بالعقار.',
    ),
  ];
}
