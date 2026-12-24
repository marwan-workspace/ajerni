import { matchTopic } from './rental-scope';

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
