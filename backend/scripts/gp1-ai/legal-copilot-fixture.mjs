const supportedLanguages = new Set(['en', 'ar']);
const filler = {
  en: new Set([
    'a',
    'an',
    'can',
    'do',
    'for',
    'how',
    'i',
    'is',
    'my',
    'of',
    'the',
    'to',
    'what',
    'when',
    'where',
  ]),
  ar: new Set(['أين', 'اين', 'عن', 'في', 'كيف', 'ما', 'متى', 'من', 'هل']),
};

function terms(text, language) {
  return new Set(
    (
      text
        .normalize('NFKD')
        .toLowerCase()
        .replace(/\p{M}/gu, '')
        .match(/[\p{L}\p{N}]+/gu) ?? []
    )
      .map((token) =>
        language === 'ar' && token.length > 4
          ? token.replace(/^ال/u, '')
          : token,
      )
      .filter((token) => token.length > 1 && !filler[language].has(token)),
  );
}

export function lookupSyntheticSource(passages, language, question) {
  if (
    !supportedLanguages.has(language) ||
    typeof question !== 'string' ||
    [...question].length > 240
  ) {
    throw new TypeError(
      'Expected a supported language and a question of up to 240 characters',
    );
  }

  const queryTerms = terms(question, language);
  const required = Math.max(2, Math.ceil(queryTerms.size / 2));
  const candidates = passages
    .filter((passage) => passage.language === language)
    .map((passage) => {
      if (passage.synthetic !== true)
        throw new TypeError(
          'Only synthetic passages are allowed in this exercise',
        );
      const passageTerms = terms(passage.excerpt, language);
      const score = [...queryTerms].filter((term) =>
        passageTerms.has(term),
      ).length;
      return { passage, score };
    })
    .filter(({ score }) => score >= required)
    .sort((left, right) => right.score - left.score);

  const [best, second] = candidates;
  if (!best || best.score === second?.score)
    return { status: 'insufficient_evidence' };
  const { sourceId, version, section, excerpt } = best.passage;
  return {
    status: 'matched',
    source: { sourceId, version, section, excerpt },
  };
}
