export type Passage = {
  language: 'en' | 'ar';
  synthetic: true;
  sourceId: string;
  version: string;
  section: string;
  excerpt: string;
};

export function lookupSyntheticSource(
  passages: Passage[],
  language: Passage['language'],
  question: string,
):
  | { status: 'insufficient_evidence' }
  | {
      status: 'matched';
      source: Omit<Passage, 'language' | 'synthetic'>;
    };
