// Finalization appends in order. Never skip a failed slot or reorder an
// unrelated gallery. A lost caption response needs inspection on restart.
export async function seedGallery(existing, plan, append) {
  const start = existing.length;
  if (start >= plan.length) return 0;
  if (existing.some((photo, i) => photo.caption !== plan[i].caption)) {
    throw new Error('Unrecognized gallery prefix. Check photos before resuming.');
  }
  for (let i = start; i < plan.length; i++) {
    await append(plan[i], i);
  }
  return plan.length - start;
}
