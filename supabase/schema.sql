-- AJERNI RELATIONAL DATABASE SCHEMA (3NF)
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. ENUMS
CREATE TYPE user_role AS ENUM ('tenant', 'lessor', 'admin');
CREATE TYPE listing_type AS ENUM ('rent', 'sale', 'both');
CREATE TYPE property_status AS ENUM ('draft', 'available', 'reserved', 'rented', 'sold', 'archived');
CREATE TYPE offer_status AS ENUM ('pending', 'accepted', 'rejected', 'countered', 'cancelled');
CREATE TYPE contract_status AS ENUM ('draft', 'pending_signatures', 'active', 'completed', 'disputed', 'terminated');
CREATE TYPE inspection_type AS ENUM ('check_in', 'check_out', 'routine');

-- 2. PROFILES (Linked to Supabase auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name VARCHAR(150) NOT NULL,
    phone_number VARCHAR(20) UNIQUE NOT NULL,
    national_id VARCHAR(50) UNIQUE,
    role user_role DEFAULT 'tenant' NOT NULL,
    avatar_url TEXT,
    is_verified BOOLEAN DEFAULT FALSE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL
);

-- 3. PROPERTIES
CREATE TABLE IF NOT EXISTS public.properties (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    owner_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    listing_purpose listing_type NOT NULL,
    status property_status DEFAULT 'available' NOT NULL,
    rental_price_monthly NUMERIC(12, 2) CHECK (rental_price_monthly >= 0),
    sale_price NUMERIC(14, 2) CHECK (sale_price >= 0),
    security_deposit NUMERIC(12, 2) DEFAULT 0.00 CHECK (security_deposit >= 0),
    city VARCHAR(100) NOT NULL,
    address_line TEXT NOT NULL,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    amenities JSONB DEFAULT '{}'::jsonb NOT NULL,
    created_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL,
    CONSTRAINT check_pricing_rules CHECK (
        (listing_purpose = 'rent' AND rental_price_monthly IS NOT NULL) OR
        (listing_purpose = 'sale' AND sale_price IS NOT NULL) OR
        (listing_purpose = 'both' AND rental_price_monthly IS NOT NULL AND sale_price IS NOT NULL)
    )
);

-- 4. RENTAL OFFERS
CREATE TABLE IF NOT EXISTS public.rental_offers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    property_id UUID NOT NULL REFERENCES public.properties(id) ON DELETE CASCADE,
    bidder_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    offered_price NUMERIC(12, 2) NOT NULL CHECK (offered_price > 0),
    proposed_start_date DATE NOT NULL,
    proposed_end_date DATE,
    status offer_status DEFAULT 'pending' NOT NULL,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL,
    CONSTRAINT check_dates CHECK (
        proposed_end_date IS NULL OR proposed_end_date > proposed_start_date
    )
);

-- 5. CONTRACTS
CREATE TABLE IF NOT EXISTS public.contracts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    property_id UUID NOT NULL REFERENCES public.properties(id) ON DELETE RESTRICT,
    lessor_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
    tenant_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
    offer_id UUID UNIQUE REFERENCES public.rental_offers(id) ON DELETE SET NULL,
    agreement_type listing_type NOT NULL,
    total_agreed_price NUMERIC(14, 2) NOT NULL CHECK (total_agreed_price > 0),
    start_date DATE NOT NULL,
    end_date DATE,
    status contract_status DEFAULT 'draft' NOT NULL,
    contract_pdf_url TEXT,
    document_hash_sha256 CHAR(64),
    lessor_signed_at TIMESTAMPTZ,
    tenant_signed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL,
    CONSTRAINT check_distinct_parties CHECK (lessor_id <> tenant_id)
);

-- 6. INSPECTIONS
CREATE TABLE IF NOT EXISTS public.inspections (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    contract_id UUID NOT NULL REFERENCES public.contracts(id) ON DELETE CASCADE,
    inspector_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
    type inspection_type NOT NULL,
    inspection_date TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL,
    defects_detected JSONB DEFAULT '[]'::jsonb NOT NULL,
    photos JSONB DEFAULT '[]'::jsonb NOT NULL,
    summary_notes TEXT,
    created_at TIMESTAMPTZ DEFAULT TIMEZONE('utc', NOW()) NOT NULL
);

-- 7. INDEXES & ROW LEVEL SECURITY
CREATE INDEX IF NOT EXISTS idx_properties_owner ON public.properties(owner_id);
CREATE INDEX IF NOT EXISTS idx_properties_status ON public.properties(status);
CREATE INDEX IF NOT EXISTS idx_rental_offers_property ON public.rental_offers(property_id);
CREATE INDEX IF NOT EXISTS idx_contracts_tenant ON public.contracts(tenant_id);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.properties ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rental_offers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contracts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inspections ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Public profiles are viewable by everyone" 
ON public.profiles FOR SELECT USING (true);

CREATE POLICY "Available properties are viewable by everyone" 
ON public.properties FOR SELECT USING (status = 'available');