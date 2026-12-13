begin;

alter table public.contract_versions add column agreement_preview jsonb;

create function ajerni_internal.snapshot_rental_agreement_preview()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  new.agreement_preview := null;
  if not exists (
    select 1 from public.contracts where id = new.contract_id and agreement_type = 'rent'
  ) then
    return new;
  end if;

  if new.previous_version_id is not null then
    select agreement_preview into new.agreement_preview
    from public.contract_versions
    where contract_id = new.contract_id and id = new.previous_version_id;
  end if;

  if new.agreement_preview is null then
    new.agreement_preview := $preview$
{
  "templateId": "residential-rental-demo-v1",
  "sections": [
    {
      "en": {
        "title": "Parties and property",
        "body": "This draft covers the rental property and the landlord and tenant linked to the accepted offer. The parties should confirm the property and their details during handover."
      },
      "ar": {
        "title": "الأطراف والعقار",
        "body": "تخص هذه المسودة العقار المؤجّر والمؤجر والمستأجر المرتبطين بالعرض المقبول. يتحقق الطرفان من بياناتهما وبيانات العقار عند التسليم."
      }
    },
    {
      "en": {
        "title": "Rent and payment",
        "body": "The monthly rent in Jordanian dinars and the lease dates appear in the terms for this version. For this demo, monthly rent is due on the first day of each month."
      },
      "ar": {
        "title": "الأجرة والدفع",
        "body": "تظهر الأجرة الشهرية بالدينار الأردني وتواريخ الإيجار ضمن شروط هذه النسخة. في هذا النموذج التجريبي، تستحق الأجرة في اليوم الأول من كل شهر."
      }
    },
    {
      "en": {
        "title": "Security deposit",
        "body": "This demo agreement has no security deposit. Any deposit terms must be agreed separately before they appear in a rental agreement."
      },
      "ar": {
        "title": "التأمين",
        "body": "لا تتضمن هذه المسودة التجريبية مبلغ تأمين. يتفق الطرفان بصورة منفصلة على أي شروط للتأمين قبل إدراجها في عقد الإيجار."
      }
    },
    {
      "en": {
        "title": "Utilities and meter readings",
        "body": "The tenant pays water and electricity from the move-in date. The owner confirms that all earlier bills are paid, and meter readings are recorded at handover so old bills stay with the owner."
      },
      "ar": {
        "title": "الفواتير وقراءات العدادات",
        "body": "يدفع المستأجر فواتير الماء والكهرباء ابتداءً من تاريخ الانتقال. يؤكد المالك سداد جميع الفواتير السابقة، وتُسجَّل قراءات العدادات عند التسليم بحيث تبقى الفواتير القديمة على المالك."
      }
    },
    {
      "en": {
        "title": "Maintenance and repairs",
        "body": "The tenant reports maintenance issues to the landlord. The parties record the issue, the work agreed and any agreed costs before scheduling repairs."
      },
      "ar": {
        "title": "الصيانة والإصلاحات",
        "body": "يبلّغ المستأجر المؤجر عن مشكلات الصيانة. يسجّل الطرفان المشكلة والعمل المتفق عليه وأي تكاليف متفق عليها قبل تحديد موعد الإصلاح."
      }
    },
    {
      "en": {
        "title": "Renewal and early termination",
        "body": "When an end date is shown, this draft ends on that date. A renewal or an agreed early ending is documented separately by both parties. An app reminder does not renew the lease."
      },
      "ar": {
        "title": "التجديد والإنهاء المبكر",
        "body": "إذا ظهر تاريخ انتهاء، تنتهي هذه المسودة في ذلك التاريخ. يوثّق الطرفان بشكل منفصل أي تجديد أو إنهاء مبكر باتفاقهما. لا يؤدي تذكير التطبيق إلى تجديد الإيجار."
      }
    },
    {
      "en": {
        "title": "Disagreements and records",
        "body": "Either party may record a disagreement and keep a copy of the version they reviewed and any handover records. The demo records reviews and changes to the draft."
      },
      "ar": {
        "title": "الخلافات والسجلات",
        "body": "يمكن لأي طرف توثيق الخلاف والاحتفاظ بنسخة من المسودة التي راجعها وأي سجلات للتسليم. يسجّل النموذج التجريبي المراجعات والتغييرات على المسودة."
      }
    }
  ]
}
$preview$::jsonb;
  end if;
  return new;
end;
$$;

revoke all on function ajerni_internal.snapshot_rental_agreement_preview() from public, anon, authenticated;
create trigger contract_versions_snapshot_preview
  before insert on public.contract_versions for each row
  execute function ajerni_internal.snapshot_rental_agreement_preview();

commit;
