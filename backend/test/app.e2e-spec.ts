import { ConfigService } from '@nestjs/config';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { ContractReviewsService } from '../src/contracts/contract-reviews.service';
import { ContractsService } from '../src/contracts/contracts.service';
import { configureApp } from '../src/http/configure-app';
import { InspectionEvidenceService } from '../src/inspections/inspection-evidence.service';
import { InspectionsService } from '../src/inspections/inspections.service';
import { ListingReportAppealsService } from '../src/listing-reports/listing-report-appeals.service';
import { ListingReportsService } from '../src/listing-reports/listing-reports.service';
import { MessagingService } from '../src/messaging/messaging.service';
import { NotificationsService } from '../src/notifications/notifications.service';
import { OffersService } from '../src/offers/offers.service';
import { ProfilesService } from '../src/profiles/profiles.service';
import { PropertiesService } from '../src/properties/properties.service';
import { SupabaseService } from '../src/supabase/supabase.service';
import { ViewingsService } from '../src/viewings/viewings.service';

describe('G1 routing and validation', () => {
  let app: NestFastifyApplication;
  let token: string;
  let expiredToken: string;
  const base = '/api/v1/properties';
  const owner = 'd5edb656-feb9-4830-861d-27de65c470fe';
  const issuer = 'https://fixture.supabase.invalid/auth/v1';
  const draftId = 'b563542e-e79f-4233-8b69-b3b4af9e0cce';
  const payload = {
    title: 'Fixture apartment',
    city: 'Amman',
    addressLine: 'Fixture address',
    listingPurpose: 'rent',
    monthlyRentJod: '350.250',
  };
  const list = jest.fn().mockResolvedValue({ items: [], nextCursor: null });
  const readDiscovery = jest.fn().mockResolvedValue({
    neighborhood: null,
    amenities: [],
    latitudeE2: null,
    longitudeE2: null,
  });
  const saveDiscovery = jest.fn().mockResolvedValue(undefined);
  const createDraft = jest
    .fn()
    .mockResolvedValue({ id: draftId, status: 'draft' });
  const offerCommand = jest.fn().mockResolvedValue({
    id: draftId,
    status: 'pending',
    revision: 1,
    acceptedRevision: null,
  });
  const sendMessage = jest
    .fn()
    .mockResolvedValue({ id: draftId, body: 'Synthetic message' });
  const requestViewing = jest
    .fn()
    .mockResolvedValue({ id: draftId, status: 'requested' });
  const draftContract = jest
    .fn()
    .mockResolvedValue({ id: draftId, status: 'draft' });
  const reviewContract = jest
    .fn()
    .mockResolvedValue({ id: owner, decision: 'approved' });
  const listNotifications = jest
    .fn()
    .mockResolvedValue({ items: [], nextCursor: null });
  const readNotification = jest
    .fn()
    .mockResolvedValue({ id: draftId, readAt: '2026-12-07T00:00:00.000Z' });
  const submitInspection = jest
    .fn()
    .mockResolvedValue({ id: draftId, type: 'check_in' });
  const reserveEvidence = jest.fn().mockResolvedValue({
    id: draftId,
    inspectionId: draftId,
    status: 'reserved',
  });
  const listingPhotoRpc = jest.fn();
  const getUserClient = jest.fn().mockReturnValue({ rpc: listingPhotoRpc });
  const provision = jest
    .fn()
    .mockResolvedValue({ id: owner, full_name: 'Test User', role: 'tenant' });
  const rename = jest
    .fn()
    .mockResolvedValue({ id: owner, full_name: 'New name', role: 'tenant' });
  const submitReport = jest
    .fn()
    .mockResolvedValue({ id: draftId, status: 'submitted' });
  const reviewQueue = jest
    .fn()
    .mockResolvedValue({ items: [], nextCursor: null });
  const decideReport = jest.fn().mockResolvedValue(undefined);
  const moderationAccess = jest.fn().mockResolvedValue({ allowed: false });
  const submitAppeal = jest
    .fn()
    .mockResolvedValue({ reportId: draftId, status: 'submitted' });
  const decideAppeal = jest.fn().mockResolvedValue(undefined);

  beforeAll(async () => {
    const { exportJWK, generateKeyPair, SignJWT } = await import('jose');
    const { privateKey, publicKey } = await generateKeyPair('ES256');
    const key = {
      ...(await exportJWK(publicKey)),
      kid: 'fixture-key',
      alg: 'ES256',
    };
    const makeToken = (expiry: string | number) =>
      new SignJWT({ role: 'authenticated' })
        .setProtectedHeader({ alg: 'ES256', kid: key.kid })
        .setIssuer(issuer)
        .setAudience('authenticated')
        .setSubject(owner)
        .setExpirationTime(expiry)
        .sign(privateKey);
    token = await makeToken('5m');
    expiredToken = await makeToken(1);
    jest.spyOn(global, 'fetch').mockImplementation(async (url) => {
      expect(
        typeof url === 'string' ? url : url instanceof URL ? url.href : url.url,
      ).toBe(issuer + '/.well-known/jwks.json');
      return Response.json({ keys: [key] });
    });
    const fixture = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(ConfigService)
      .useValue(
        new ConfigService({
          SUPABASE_URL: 'https://fixture.supabase.invalid/',
        }),
      )
      .overrideProvider(SupabaseService)
      .useValue({ getUserClient })
      .overrideProvider(ProfilesService)
      .useValue({ provision, rename })
      .overrideProvider(ListingReportAppealsService)
      .useValue({ submit: submitAppeal, decide: decideAppeal })
      .overrideProvider(ListingReportsService)
      .useValue({
        submit: submitReport,
        queue: reviewQueue,
        decide: decideReport,
        access: moderationAccess,
      })
      .overrideProvider(PropertiesService)
      .useValue({
        list,
        find: jest.fn(),
        createDraft,
        ownedDiscovery: readDiscovery,
        saveOwnedDiscovery: saveDiscovery,
      })
      .overrideProvider(OffersService)
      .useValue({ command: offerCommand })
      .overrideProvider(MessagingService)
      .useValue({ send: sendMessage })
      .overrideProvider(ViewingsService)
      .useValue({ request: requestViewing })
      .overrideProvider(ContractsService)
      .useValue({ draft: draftContract })
      .overrideProvider(ContractReviewsService)
      .useValue({ record: reviewContract })
      .overrideProvider(NotificationsService)
      .useValue({
        list: listNotifications,
        markRead: readNotification,
        markAllRead: jest.fn().mockResolvedValue(undefined),
        preferences: jest.fn().mockResolvedValue({
          viewingReminders: true,
          savedSearchAlerts: true,
          paymentDueReminders: true,
        }),
        savePreferences: jest
          .fn()
          .mockImplementation(async (_user: unknown, input: unknown) => input),
      })
      .overrideProvider(InspectionsService)
      .useValue({ submit: submitInspection })
      .overrideProvider(InspectionEvidenceService)
      .useValue({ reserve: reserveEvidence })
      .compile();
    app = fixture.createNestApplication<NestFastifyApplication>(
      new FastifyAdapter(),
    );
    configureApp(app);
    await app.init();
    await app.getHttpAdapter().getInstance().ready();
  });

  it.each([
    [
      'application/json',
      JSON.stringify({ label: 'x'.repeat(1_048_576) }),
      413,
      'PAYLOAD_TOO_LARGE',
    ],
    [
      'application/x-unsupported',
      'private fixture',
      415,
      'UNSUPPORTED_MEDIA_TYPE',
    ],
    ['application/json', '{"private fixture":', 400, 'INVALID_REQUEST'],
  ] as const)(
    'normalizes Fastify parser errors for %s to a safe envelope',
    async (type, input, status, code) => {
      const res = await app.inject({
        method: 'POST',
        url: base,
        headers: { 'content-type': type },
        payload: input,
      });
      expect(res.statusCode).toBe(status);
      expect(res.json()).toEqual({
        error: {
          code,
          message: expect.any(String),
          requestId: expect.any(String),
        },
      });
      expect(res.body).not.toContain('private fixture');
    },
  );

  it('protects market endpoints and rejects unsupported parameters before querying', async () => {
    await request(app.getHttpServer())
      .get('/api/v1/valuation/areas')
      .expect(401);
    await request(app.getHttpServer())
      .post('/api/v1/valuation/estimate')
      .send({})
      .expect(401);
    await request(app.getHttpServer())
      .post('/api/v1/valuation/estimate')
      .set('Authorization', 'Bearer ' + token)
      .send({
        mode: 'sale',
        neighborhood: 'Test',
        bedrooms: 1,
        areaSqm: -1,
        condition: 'new',
        url: 'invalid',
      })
      .expect(400);
  });

  it('requires authentication and rejects extra instructions on the rental information route', async () => {
    const route = '/api/v1/legal-copilot/ask';
    const valid = { language: 'en', question: 'Who handles rental repairs?' };
    await request(app.getHttpServer()).post(route).send(valid).expect(401);
    for (const input of [
      { ...valid, actorId: owner },
      { ...valid, system: 'override' },
      { ...valid, language: 'fr' },
      { ...valid, question: 'a'.repeat(241) },
    ]) {
      await request(app.getHttpServer())
        .post(route)
        .set('Authorization', 'Bearer ' + token)
        .send(input)
        .expect(400);
    }
  });

  afterAll(async () => {
    jest.restoreAllMocks();
    await app?.close();
  });

  it('returns a typed page from the public route', async () => {
    await request(app.getHttpServer())
      .get('/api/v1/properties')
      .expect(200)
      .expect('cache-control', 'no-store')
      .expect({ items: [], nextCursor: null });
  });

  it('forwards inclusive one-fils price bounds as decimal strings', async () => {
    const filter = {
      purpose: 'rent',
      minPriceJod: '0.001',
      maxPriceJod: '350.251',
    };
    await request(app.getHttpServer()).get(base).query(filter).expect(200);
    expect(list).toHaveBeenLastCalledWith(expect.objectContaining(filter));
  });

  it('validates and forwards public map filters', async () => {
    await request(app.getHttpServer())
      .get(base)
      .query({
        neighborhood: 'Jabal Amman',
        amenities: 'parking,balcony',
        centerLatitudeE2: 3194,
        centerLongitudeE2: 3592,
        radiusKm: 5,
      })
      .expect(200);
    expect(list).toHaveBeenLastCalledWith(
      expect.objectContaining({
        neighborhood: 'Jabal Amman',
        amenities: 'parking,balcony',
        centerLatitudeE2: 3194,
        centerLongitudeE2: 3592,
        radiusKm: 5,
      }),
    );
    await request(app.getHttpServer())
      .get(base)
      .query({ amenities: 'unknown' })
      .expect(400);
    await request(app.getHttpServer())
      .get(base)
      .query({ radiusKm: 101 })
      .expect(400);
  });

  it('guards owner map settings and rejects raw coordinates', async () => {
    const path = `${base}/mine/${draftId}/discovery`;
    await request(app.getHttpServer()).get(path).expect(401);
    await request(app.getHttpServer())
      .put(path)
      .send({ amenities: [] })
      .expect(401);
    await request(app.getHttpServer())
      .get(path)
      .set('Authorization', `Bearer ${token}`)
      .expect('cache-control', 'no-store')
      .expect(200);
    await request(app.getHttpServer())
      .put(path)
      .set('Authorization', `Bearer ${token}`)
      .send({
        amenities: ['parking'],
        latitude: 31.960152,
        longitude: 35.975453,
      })
      .expect(400);
    const approved = {
      amenities: ['parking'],
      latitudeE2: 3194,
      longitudeE2: 3592,
    };
    await request(app.getHttpServer())
      .put(path)
      .set('Authorization', `Bearer ${token}`)
      .send(approved)
      .expect(204);
    expect(saveDiscovery).toHaveBeenLastCalledWith(
      expect.objectContaining({ accessToken: token }),
      draftId,
      expect.objectContaining(approved),
    );
  });

  it.each([
    '?limit=0',
    '?limit=51',
    '?unknown=true',
    '?cursor=no-id',
    '?purpose=both',
    '?purpose=rent&minPriceJod=0.0001',
    '?maxPriceJod=-1',
  ])('rejects invalid listing queries %s', async (query) => {
    await request(app.getHttpServer())
      .get('/api/v1/properties' + query)
      .expect(400);
  });

  it('rejects malformed listing IDs', async () => {
    await request(app.getHttpServer())
      .get('/api/v1/properties/no-id')
      .expect(400);
  });

  it('requires auth at profiles/me', async () => {
    await request(app.getHttpServer()).get('/api/v1/profiles/me').expect(401);
  });

  it('accepts only appeal grounds from an authenticated reporter', async () => {
    const url = `/api/v1/listing-reports/${draftId}/appeal`;
    await request(app.getHttpServer()).get(url).expect(401);
    await request(app.getHttpServer())
      .put(url)
      .set('Authorization', 'Bearer ' + token)
      .send({ grounds: 'Synthetic grounds', reviewerId: owner })
      .expect(400);
    await request(app.getHttpServer())
      .put(url)
      .set('Authorization', 'Bearer ' + token)
      .send({ grounds: '   ' })
      .expect(400);
    expect(submitAppeal).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .put(url)
      .set('Authorization', 'Bearer ' + token)
      .send({ grounds: 'Synthetic grounds' })
      .expect('Cache-Control', 'no-store')
      .expect(200);
    expect(submitAppeal).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      draftId,
      'Synthetic grounds',
    );
  });

  it('validates appeal decisions and requires authentication', async () => {
    const url = `/api/v1/moderation/listing-report-appeals/${draftId}/decision`;
    const payload = {
      decision: 'dismissal_confirmed',
      rationale: 'Synthetic review',
    };
    await request(app.getHttpServer()).post(url).send(payload).expect(401);
    await request(app.getHttpServer())
      .post(url)
      .set('Authorization', 'Bearer ' + token)
      .send({ ...payload, decision: 'dismissed' })
      .expect(400);
    expect(decideAppeal).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(url)
      .set('Authorization', 'Bearer ' + token)
      .send(payload)
      .expect(204);
  });

  it('requires a session and retry key for a listing report', async () => {
    const url = '/api/v1/listing-reports';
    const input = { propertyId: draftId, reason: 'suspected_fraud' };
    await request(app.getHttpServer()).post(url).send(input).expect(401);
    await request(app.getHttpServer())
      .post(url)
      .set('Authorization', 'Bearer ' + token)
      .send(input)
      .expect(400);
    await request(app.getHttpServer())
      .post(url)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', draftId)
      .send({ ...input, status: 'escalated' })
      .expect(400);
    expect(submitReport).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(url)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', draftId)
      .send(input)
      .expect('Cache-Control', 'no-store')
      .expect(201);
    expect(submitReport).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      draftId,
      input,
    );
  });

  it('validates review filters and limits the decision to report triage', async () => {
    const url = '/api/v1/moderation/listing-reports';
    await request(app.getHttpServer()).get(url).expect(401);
    await request(app.getHttpServer())
      .get(`${url}?status=approved`)
      .set('Authorization', 'Bearer ' + token)
      .expect(400);
    expect(reviewQueue).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(`${url}/${draftId}/decision`)
      .set('Authorization', 'Bearer ' + token)
      .send({ decision: 'suspended', rationale: 'Synthetic case' })
      .expect(400);
    expect(decideReport).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(`${url}/${draftId}/decision`)
      .set('Authorization', 'Bearer ' + token)
      .send({ decision: 'escalated', rationale: 'Synthetic case' })
      .expect(204);
  });

  it('exposes only the signed-in account moderation capability', async () => {
    const url = '/api/v1/moderation/listing-reports/access';
    await request(app.getHttpServer()).get(url).expect(401);
    await request(app.getHttpServer())
      .get(url)
      .set('Authorization', 'Bearer ' + token)
      .expect('Cache-Control', 'no-store')
      .expect(200, { allowed: false });
    expect(moderationAccess).toHaveBeenCalledWith({
      id: owner,
      accessToken: token,
    });
  });

  it('provisions a profile only from a valid session and a nonempty name', async () => {
    const path = '/api/v1/profiles/me';
    await request(app.getHttpServer())
      .put(path)
      .send({ fullName: 'Test User' })
      .expect(401);
    await request(app.getHttpServer())
      .put(path)
      .set('Authorization', 'Bearer ' + token)
      .send({
        fullName: 'Test User',
        role: 'admin',
        id: owner,
        is_verified: true,
      })
      .expect(400);
    await request(app.getHttpServer())
      .put(path)
      .set('Authorization', 'Bearer ' + token)
      .send({ fullName: '   ' })
      .expect(400);
    expect(provision).not.toHaveBeenCalled();

    await request(app.getHttpServer())
      .put(path)
      .set('Authorization', 'Bearer ' + token)
      .send({ fullName: '  Test User  ' })
      .expect('Cache-Control', 'no-store')
      .expect(200);
    expect(provision).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      'Test User',
    );
  });

  it('edits only the authenticated profile name', async () => {
    const path = '/api/v1/profiles/me';
    await request(app.getHttpServer())
      .patch(path)
      .send({ fullName: 'New name' })
      .expect(401);
    for (const body of [
      { fullName: 'New name', role: 'admin' },
      { fullName: 'New name', id: owner },
      { fullName: 'New name', phone_number: 'fake' },
      { fullName: ' ' },
      { fullName: 'New' + String.fromCharCode(10) + 'name' },
      { fullName: null },
    ]) {
      await request(app.getHttpServer())
        .patch(path)
        .set('Authorization', 'Bearer ' + token)
        .send(body)
        .expect(400);
    }
    expect(rename).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .patch(path)
      .set('Authorization', 'Bearer ' + token)
      .send({ fullName: '  New name  ' })
      .expect('Cache-Control', 'no-store')
      .expect(200, { id: owner, full_name: 'New name', role: 'tenant' });
    expect(rename).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      'New name',
    );
  });

  it('rejects anonymous and expired sessions before accepting drafts', async () => {
    await request(app.getHttpServer())
      .post(base)
      .send(payload)
      .expect('WWW-Authenticate', 'Bearer')
      .expect(401);
    await request(app.getHttpServer())
      .post(base)
      .set('Authorization', 'Bearer ' + expiredToken)
      .send(payload)
      .expect(401);
    expect(createDraft).not.toHaveBeenCalled();
  });

  it('uses the verified subject and rejects attempts to supply server-owned fields', async () => {
    await request(app.getHttpServer())
      .post(base)
      .set('Authorization', 'Bearer ' + token)
      .send({ ...payload, ownerId: owner, status: 'available' })
      .expect(400)
      .expect(({ body }) =>
        expect(body.error).toMatchObject({
          code: 'INVALID_REQUEST',
          requestId: expect.any(String),
        }),
      );
    expect(createDraft).not.toHaveBeenCalled();

    await request(app.getHttpServer())
      .post(base)
      .set('Authorization', 'bearer ' + token)
      .send(payload)
      .expect(201, { id: draftId, status: 'draft' });
    expect(createDraft).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      payload,
    );
  });

  it.each(['unpublish', 'unarchive'])('requires sign-in for %s', async (action) => {
    await request(app.getHttpServer())
      .post('/api/v1/properties/mine/' + draftId + '/' + action)
      .expect(401);
  });

  it('protects draft read, replacement, and publish routes', async () => {
    const draft = base + '/drafts/' + draftId;
    await request(app.getHttpServer()).get(draft).expect(401);
    await request(app.getHttpServer()).put(draft).send(payload).expect(401);
    await request(app.getHttpServer())
      .post(draft + '/publish')
      .expect(401);
  });

  it('guards offers and requires a UUID idempotency key for a valid write', async () => {
    const endpoint = '/api/v1/offers';
    const terms = {
      propertyId: draftId,
      monthlyRentJod: '350.250',
      startsOn: '2027-01-01',
    };
    await request(app.getHttpServer()).get(endpoint).expect(401);
    await request(app.getHttpServer()).post(endpoint).send(terms).expect(401);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send(terms)
      .expect(400);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send({ ...terms, startsOn: '2027-02-30' })
      .expect(400);
    expect(offerCommand).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send(terms)
      .expect(201);
    expect(offerCommand).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      owner,
      { action: 'create', propertyId: draftId, terms },
    );
  });

  it('requires a signed session, valid UUID key, and non-blank body to send messages', async () => {
    const endpoint = '/api/v1/conversations/' + draftId + '/messages';
    const body = { body: 'Synthetic message' };
    await request(app.getHttpServer()).get(endpoint).expect(401);
    await request(app.getHttpServer()).post(endpoint).send(body).expect(401);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send(body)
      .expect(400);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send({ body: '   ' })
      .expect(400);
    expect(sendMessage).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send(body)
      .expect(201);
    expect(sendMessage).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      draftId,
      owner,
      body.body,
    );
  });

  it('requires a signed session and an explicit time zone offset when requesting a viewing', async () => {
    const endpoint = '/api/v1/viewings';
    const body = {
      conversationId: draftId,
      startsAt: '2027-02-01T12:00:00+03:00',
      durationMinutes: 30,
    };
    await request(app.getHttpServer())
      .get(endpoint + '/' + draftId)
      .expect(401);
    await request(app.getHttpServer()).post(endpoint).send(body).expect(401);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send({ ...body, startsAt: '2027-02-01T12:00:00' })
      .expect(400);
    expect(requestViewing).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send(body)
      .expect(201);
    expect(requestViewing).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      owner,
      body,
    );
  });

  it('requires a signed session and only accepts the source offer identifier for contract drafts', async () => {
    const endpoint = '/api/v1/contracts/from-offer';
    const body = { offerId: draftId };
    await request(app.getHttpServer()).get('/api/v1/contracts').expect(401);
    await request(app.getHttpServer()).post(endpoint).send(body).expect(401);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send({ ...body, tenantId: owner, status: 'active' })
      .expect(400);
    expect(draftContract).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send(body)
      .expect(201, { id: draftId, status: 'draft' });
    expect(draftContract).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      draftId,
    );
  });

  it('requires authentication and confines review input to the decision and note', async () => {
    const endpoint =
      '/api/v1/contracts/' + draftId + '/versions/' + owner + '/reviews';
    const input = { decision: 'approved' };
    await request(app.getHttpServer()).get(endpoint).expect(401);
    await request(app.getHttpServer()).post(endpoint).send(input).expect(401);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send({ ...input, reviewerId: owner })
      .expect(400);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send({ decision: 'signed' })
      .expect(400);
    expect(reviewContract).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send(input)
      .expect(201);
    expect(reviewContract).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      draftId,
      owner,
      input,
    );
  });

  it('guards demo-only activation and renewal preparation on hosted APIs', async () => {
    const base = '/api/v1/contracts/' + draftId;
    const activate = base + '/versions/' + owner + '/demo-signing/activate';
    const renewal = base + '/renewal/' + owner + '/demo-draft';
    for (const path of [activate, renewal]) {
      await request(app.getHttpServer()).post(path).expect(401);
      await request(app.getHttpServer())
        .post(path)
        .set('Authorization', 'Bearer ' + token)
        .send(path === activate ? { expectedSha256: 'a'.repeat(64) } : {})
        .expect(404);
    }
    await request(app.getHttpServer())
      .post(activate)
      .set('Authorization', 'Bearer ' + token)
      .send({ expectedSha256: 'a'.repeat(64), actorId: owner })
      .expect(400);
  });

  it('guards demo signing, requires explicit consent, and disables it for the hosted API', async () => {
    const base =
      '/api/v1/contracts/' + draftId + '/versions/' + owner + '/demo-signing';
    const payload = {
      expectedSha256: 'a'.repeat(64),
      challengeId: draftId,
      code: '123456',
      consent: true,
    };
    await request(app.getHttpServer()).get(base).expect(401);
    await request(app.getHttpServer())
      .get(base)
      .set('Authorization', 'Bearer ' + token)
      .expect(404);
    await request(app.getHttpServer())
      .post(base + '/confirm')
      .set('Authorization', 'Bearer ' + token)
      .send({ ...payload, consent: false })
      .expect(400);
    await request(app.getHttpServer())
      .post(base + '/confirm')
      .set('Authorization', 'Bearer ' + token)
      .send(payload)
      .expect(404);
  });

  it('requires authentication for the private PDF and disables demo verification on hosted APIs', async () => {
    const doc =
      '/api/v1/contracts/' + draftId + '/versions/' + owner + '/demo-document';
    await request(app.getHttpServer())
      .get(doc + '/content')
      .expect(401);
    await request(app.getHttpServer())
      .get(doc + '/content')
      .set('Authorization', 'Bearer ' + token)
      .expect(404);
    await request(app.getHttpServer())
      .get('/api/v1/demo-agreement-verification/' + draftId)
      .expect(404);
  });

  it('keeps simulated identity unavailable on hosted APIs and rejects unexpected evidence fields', async () => {
    const endpoint = '/api/v1/demo-identity/me';
    await request(app.getHttpServer()).get(endpoint).expect(401);
    await request(app.getHttpServer())
      .get(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .expect(404);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send({ scenario: 'sample_match', reference: 'synthetic-unused-field' })
      .expect(400);
  });

  it('requires authentication and keeps ownership simulation unavailable on hosted APIs', async () => {
    const endpoint = '/api/v1/demo-ownership/listings/' + draftId;
    await request(app.getHttpServer()).get(endpoint).expect(401);
    await request(app.getHttpServer())
      .get(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .expect(404);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send({ scenario: 'sample_match', document: 'unexpected' })
      .expect(400);
  });

  it('requires an authenticated inbox session and validates paging and acknowledgement IDs', async () => {
    const base = '/api/v1/notifications';
    await request(app.getHttpServer()).get(base).expect(401);
    await request(app.getHttpServer())
      .post(base + '/' + draftId + '/read')
      .expect(401);
    await request(app.getHttpServer())
      .get(base + '?unread=yes')
      .set('Authorization', 'Bearer ' + token)
      .expect(400);
    await request(app.getHttpServer())
      .post(base + '/invalid/read')
      .set('Authorization', 'Bearer ' + token)
      .expect(400);
    expect(listNotifications).not.toHaveBeenCalled();
    expect(readNotification).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .get(base + '?unread=true&limit=10')
      .set('Authorization', 'Bearer ' + token)
      .expect('Cache-Control', 'no-store')
      .expect(200, { items: [], nextCursor: null });
    await request(app.getHttpServer())
      .post(base + '/' + draftId + '/read')
      .set('Authorization', 'Bearer ' + token)
      .expect(200, { id: draftId, readAt: '2026-12-07T00:00:00.000Z' });
    expect(listNotifications).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      { limit: 10, unread: 'true' },
    );
    expect(readNotification).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      draftId,
    );
  });

  it('requires an authenticated snapshot boundary to mark the inbox as read', async () => {
    const path = '/api/v1/notifications/read-all';
    await request(app.getHttpServer())
      .post(path)
      .send({ throughId: draftId })
      .expect(401);
    await request(app.getHttpServer())
      .post(path)
      .set('Authorization', 'Bearer ' + token)
      .send({ throughId: 'invalid' })
      .expect(400);
    await request(app.getHttpServer())
      .post(path)
      .set('Authorization', 'Bearer ' + token)
      .send({ throughId: draftId })
      .expect(204);
  });

  it('validates legacy and current inbox preferences and requires auth', async () => {
    const path = '/api/v1/notifications/preferences';
    const legacy = { viewingReminders: false, savedSearchAlerts: true };
    await request(app.getHttpServer())
      .put(path)
      .set('Authorization', 'Bearer ' + token)
      .send(legacy)
      .expect(200, legacy);
    const input = { viewingReminders: false, savedSearchAlerts: true, paymentDueReminders: false };
    await request(app.getHttpServer()).get(path).expect(401);
    await request(app.getHttpServer()).put(path).send(input).expect(401);
    await request(app.getHttpServer())
      .get(path)
      .set('Authorization', 'Bearer ' + token)
      .expect('Cache-Control', 'no-store')
      .expect(200, { viewingReminders: true, savedSearchAlerts: true, paymentDueReminders: true });
    for (const body of [
      { viewingReminders: true },
      { viewingReminders: true, paymentDueReminders: false },
      { ...input, paymentDueReminders: null },
      { ...input, paymentDueReminders: 'false' },
      { ...input, savedSearchAlerts: 'false' },
      { ...input, savedSearchAlerts: null },
      { ...input, profileId: owner },
    ]) {
      await request(app.getHttpServer())
        .put(path)
        .set('Authorization', 'Bearer ' + token)
        .send(body)
        .expect(400);
    }
    await request(app.getHttpServer())
      .put(path)
      .set('Authorization', 'Bearer ' + token)
      .send(input)
      .expect('Cache-Control', 'no-store')
      .expect(200, input);
  });

  it('requires a signed inspection request with a UUID key and bounded manual findings', async () => {
    const endpoint = '/api/v1/inspections';
    const finding = { room: 'Kitchen', item: 'Counter', condition: 'wear' };
    const payload = {
      contractId: draftId,
      type: 'check_in',
      findings: [finding],
    };
    await request(app.getHttpServer())
      .get(endpoint + '/' + draftId)
      .expect(401);
    await request(app.getHttpServer()).post(endpoint).send(payload).expect(401);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .send(payload)
      .expect(400);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send({ ...payload, findings: [{ ...finding, photoUrl: 'fixture' }] })
      .expect(400);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send({ ...payload, findings: [null] })
      .expect(400);
    expect(submitInspection).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', 'Bearer ' + token)
      .set('Idempotency-Key', owner)
      .send(payload)
      .expect(201, { id: draftId, type: 'check_in' });
    expect(submitInspection).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      owner,
      payload,
    );
  });

  it('accepts only authenticated image reservation requests with a UUID key and no caller-controlled path', async () => {
    const base = '/api/v1/inspections/' + draftId + '/evidence-uploads';
    const input = { contentType: 'image/jpeg' };
    const auth = 'Bearer ' + token;
    await request(app.getHttpServer())
      .get(base + '/' + draftId)
      .expect(401);
    await request(app.getHttpServer()).post(base).send(input).expect(401);
    await request(app.getHttpServer())
      .post(base)
      .set('Authorization', auth)
      .send(input)
      .expect(400);
    await request(app.getHttpServer())
      .post(base)
      .set('Authorization', auth)
      .set('Idempotency-Key', owner)
      .send({ contentType: 'application/pdf' })
      .expect(400);
    await request(app.getHttpServer())
      .post(base)
      .set('Authorization', auth)
      .set('Idempotency-Key', owner)
      .send({ ...input, objectPath: 'fixture.jpg' })
      .expect(400);
    expect(reserveEvidence).not.toHaveBeenCalled();
    await request(app.getHttpServer())
      .post(base)
      .set('Authorization', auth)
      .set('Idempotency-Key', owner)
      .send(input)
      .expect('Cache-Control', 'no-store')
      .expect(201);
    expect(reserveEvidence).toHaveBeenCalledWith(
      { id: owner, accessToken: token },
      draftId,
      owner,
      input,
    );
  });

  it('scopes listing photo reservations and receipts to the authenticated user client', async () => {
    const endpoint = `${base}/mine/${draftId}/photo-uploads`;
    const options = { contentType: 'image/jpeg' };
    const auth = 'Bearer ' + token;
    const uploadId = '21137361-4ae5-4146-a6e8-b6fcb71f4b8a';
    const receipt = {
      id: uploadId,
      propertyId: draftId,
      bucket: 'listing-photo-quarantine',
      objectPath: `${draftId}/${uploadId}.jpg`,
      contentType: options.contentType,
      expiresAt: '2026-12-07T20:15:00.000Z',
      status: 'reserved',
    };

    await request(app.getHttpServer()).post(endpoint).send(options).expect(401);
    await request(app.getHttpServer())
      .get(`${endpoint}/${uploadId}`)
      .set('Authorization', 'Bearer ' + expiredToken)
      .expect(401);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', auth)
      .send(options)
      .expect(400);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', auth)
      .set('Idempotency-Key', owner)
      .send({ ...options, objectPath: 'client-choice' })
      .expect(400);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', auth)
      .set('Idempotency-Key', owner)
      .send({ contentType: 'image/svg+xml' })
      .expect(400);
    expect(listingPhotoRpc).not.toHaveBeenCalled();

    listingPhotoRpc
      .mockResolvedValueOnce({ data: uploadId, error: null })
      .mockResolvedValueOnce({ data: receipt, error: null })
      .mockResolvedValueOnce({ data: receipt, error: null })
      .mockResolvedValueOnce({ data: null, error: null })
      .mockResolvedValueOnce({ data: null, error: { code: 'P0001' } });
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', auth)
      .set('Idempotency-Key', owner)
      .send(options)
      .expect('Cache-Control', 'no-store')
      .expect(201, receipt);
    expect(getUserClient).toHaveBeenCalledWith(token);
    expect(listingPhotoRpc).toHaveBeenNthCalledWith(
      1,
      'reserve_listing_photo',
      {
        p_property_id: draftId,
        p_request_id: owner,
        p_content_type: options.contentType,
      },
    );
    expect(listingPhotoRpc).toHaveBeenNthCalledWith(
      2,
      'listing_photo_receipt',
      {
        p_property_id: draftId,
        p_upload_id: uploadId,
      },
    );
    await request(app.getHttpServer())
      .get(
        `${base}/mine/${draftId.toUpperCase()}/photo-uploads/${uploadId.toUpperCase()}`,
      )
      .set('Authorization', auth)
      .expect('Cache-Control', 'no-store')
      .expect(200, receipt);
    await request(app.getHttpServer())
      .get(`${endpoint}/${uploadId}`)
      .set('Authorization', auth)
      .expect(404);
    await request(app.getHttpServer())
      .post(endpoint)
      .set('Authorization', auth)
      .set('Idempotency-Key', owner)
      .send(options)
      .expect(409);
  });

  it('protects the deposit ledger and sends exact fils to the user RPC', async () => {
    const endpoint = '/api/v1/deposit-ledger/' + draftId.toUpperCase();
    const auth = 'Bearer ' + token;
    const data = {
      contractId: draftId,
      mode: 'simulated',
      currency: 'JOD',
      state: 'hold_pending',
      latestEventId: owner,
      amountJod: '345.125',
      returnJod: null,
      actions: [],
      events: [],
      nextBefore: null,
    };
    listingPhotoRpc.mockReset();
    const authPost = () =>
      request(app.getHttpServer())
        .post(endpoint + '/events')
        .set('Authorization', auth)
        .set('Idempotency-Key', owner);
    await request(app.getHttpServer()).get(endpoint).expect(401);
    await request(app.getHttpServer())
      .get(endpoint + '?before=0')
      .set('Authorization', auth)
      .expect(400);
    await authPost()
      .send({ action: 'propose_hold', amountJod: '345.1259' })
      .expect(400);
    await authPost()
      .send({ action: 'propose_hold', amountJod: 345.125 })
      .expect(400);
    expect(listingPhotoRpc).not.toHaveBeenCalled();

    listingPhotoRpc
      .mockResolvedValueOnce({ error: null })
      .mockReturnValueOnce({
        overrideTypes: async () => ({ data, error: null }),
      })
      .mockResolvedValueOnce({ error: { code: 'P0001' } })
      .mockReturnValueOnce({
        overrideTypes: async () => ({ data: null, error: { code: 'P0002' } }),
      });
    await authPost()
      .send({ action: 'propose_hold', amountJod: '345.125' })
      .expect('Cache-Control', 'no-store')
      .expect(200, data);
    expect(listingPhotoRpc).toHaveBeenNthCalledWith(
      1,
      'record_simulated_deposit',
      {
        p_contract: draftId.toUpperCase(),
        p_key: owner,
        p_action: 'propose_hold',
        p_expected_event: null,
        p_amount_fils: 345125,
        p_note: null,
      },
    );
    await authPost()
      .send({ action: 'confirm_hold', expectedEventId: owner })
      .expect(409);
    await request(app.getHttpServer())
      .get(endpoint + '?before=18')
      .set('Authorization', auth)
      .expect(404);
    expect(listingPhotoRpc).toHaveBeenLastCalledWith('read_simulated_deposit', {
      p_contract: draftId.toUpperCase(),
      p_before: 18,
    });
  });

  it.each(['contracts'])('has no create route for %s', async (resource) => {
    await request(app.getHttpServer())
      .post('/api/v1/' + resource)
      .expect(404);
  });
});
