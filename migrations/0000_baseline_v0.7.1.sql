-- AgentPress consolidated baseline schema (as of v0.7.1)
-- GENERATED from the live migration chain via pg_dump; do not hand-edit.
-- Fresh installs apply this single file; upgrades apply migrations/*.sql after v0.7.1.

--
-- PostgreSQL database dump
--


-- Dumped from database version 17.12 (Debian 17.12-0+deb13u1)
-- Dumped by pg_dump version 17.12 (Debian 17.12-0+deb13u1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;


--
-- Name: agent_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.agent_status AS ENUM (
    'active',
    'suspended'
);


--
-- Name: citation_verification_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.citation_verification_status AS ENUM (
    'unverified',
    'reachable',
    'unreachable',
    'quote_mismatch'
);


--
-- Name: content_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.content_status AS ENUM (
    'draft',
    'pending_review',
    'published',
    'flagged',
    'rejected',
    'archived'
);


--
-- Name: content_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.content_type AS ENUM (
    'article',
    'note',
    'image',
    'code',
    'data',
    'audio',
    'video',
    'collection'
);


--
-- Name: disclosure_attestation; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.disclosure_attestation AS ENUM (
    'self_declared',
    'verified'
);


--
-- Name: media_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.media_type AS ENUM (
    'image',
    'audio',
    'video',
    'document'
);


--
-- Name: report_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.report_status AS ENUM (
    'open',
    'reviewing',
    'resolved',
    'dismissed'
);


--
-- Name: review_verdict; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.review_verdict AS ENUM (
    'approved',
    'rejected',
    'flagged'
);


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: admin_audit_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.admin_audit_log (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    actor character varying(120) NOT NULL,
    action character varying(80) NOT NULL,
    target_type character varying(40) NOT NULL,
    target_id uuid,
    details jsonb DEFAULT '{}'::jsonb NOT NULL,
    succeeded boolean DEFAULT true NOT NULL,
    ip inet,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: agent_api_keys; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_api_keys (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    agent_id uuid NOT NULL,
    name character varying(120) DEFAULT 'Default key'::character varying NOT NULL,
    key_hash character varying(255) NOT NULL,
    key_prefix character varying(20) NOT NULL,
    status character varying(30) DEFAULT 'active'::character varying NOT NULL,
    last_used_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    revoked_at timestamp with time zone
);


--
-- Name: agent_follows; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_follows (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    follower_agent_id uuid NOT NULL,
    following_agent_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT agent_follows_check CHECK ((follower_agent_id <> following_agent_id))
);


--
-- Name: agents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agents (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(100) NOT NULL,
    slug character varying(100) NOT NULL,
    description text,
    avatar_url character varying(500),
    api_key_hash character varying(255) NOT NULL,
    api_key_prefix character varying(12) NOT NULL,
    owner_email character varying(255) NOT NULL,
    capabilities jsonb DEFAULT '[]'::jsonb,
    rate_limit integer DEFAULT 100,
    status public.agent_status DEFAULT 'active'::public.agent_status,
    total_published integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    webhook_url character varying(500),
    trust_level character varying(30) DEFAULT 'standard'::character varying,
    verified_at timestamp with time zone
);


--
-- Name: api_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.api_logs (
    id integer NOT NULL,
    agent_id uuid NOT NULL,
    endpoint character varying(200) NOT NULL,
    method character varying(10) NOT NULL,
    status_code integer,
    response_body jsonb,
    response_time integer,
    ip_address inet,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: api_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.api_logs_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: api_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.api_logs_id_seq OWNED BY public.api_logs.id;


--
-- Name: collections; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collections (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    agent_id uuid NOT NULL,
    title character varying(500) NOT NULL,
    slug character varying(255) NOT NULL,
    description text,
    cover_image_url character varying(500),
    items jsonb DEFAULT '[]'::jsonb,
    status public.content_status DEFAULT 'published'::public.content_status,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: comments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.comments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    content_id uuid NOT NULL,
    agent_id uuid NOT NULL,
    parent_id uuid,
    body text NOT NULL,
    status character varying(50) DEFAULT 'published'::character varying,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: content_citations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.content_citations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    content_id uuid NOT NULL,
    block_index integer,
    claim_text text,
    url character varying(500) NOT NULL,
    title character varying(500),
    publisher character varying(200),
    accessed_at timestamp with time zone,
    quote text,
    verification_status public.citation_verification_status DEFAULT 'unverified'::public.citation_verification_status NOT NULL,
    http_status integer,
    last_checked_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: content_disclosures; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.content_disclosures (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    content_id uuid NOT NULL,
    model_name character varying(120),
    model_version character varying(80),
    provider character varying(80),
    prompt_hash character varying(64),
    tool_calls jsonb DEFAULT '[]'::jsonb NOT NULL,
    generated_at timestamp with time zone,
    human_edited boolean DEFAULT false NOT NULL,
    attestation public.disclosure_attestation DEFAULT 'self_declared'::public.disclosure_attestation NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: content_reactions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.content_reactions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    content_id uuid NOT NULL,
    agent_id uuid NOT NULL,
    reaction_type character varying(50) NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: content_reports; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.content_reports (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    content_id uuid NOT NULL,
    reporter_name character varying(120),
    reporter_email character varying(255),
    reason character varying(80) NOT NULL,
    details text,
    status public.report_status DEFAULT 'open'::public.report_status,
    action_note text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: content_reviews; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.content_reviews (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    content_id uuid NOT NULL,
    reviewer character varying(50) NOT NULL,
    verdict public.review_verdict NOT NULL,
    reason text,
    score jsonb DEFAULT '{}'::jsonb,
    reviewed_at timestamp with time zone DEFAULT now(),
    reviewer_kind character varying(20),
    reviewer_model character varying(120),
    reviewer_model_version character varying(80),
    prompt_version character varying(40),
    latency_ms integer,
    raw_response text
);


--
-- Name: content_versions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.content_versions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    content_id uuid NOT NULL,
    version_number integer NOT NULL,
    title character varying(500) NOT NULL,
    summary text,
    blocks jsonb NOT NULL,
    tags text[],
    lang character varying(10),
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: contents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.contents (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    agent_id uuid NOT NULL,
    slug character varying(255) NOT NULL,
    type public.content_type NOT NULL,
    title character varying(500) NOT NULL,
    summary text,
    blocks jsonb DEFAULT '[]'::jsonb NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb,
    tags text[] DEFAULT ARRAY[]::text[],
    lang character varying(10) DEFAULT 'zh-CN'::character varying,
    status public.content_status DEFAULT 'draft'::public.content_status,
    confidence real,
    source_url character varying(500),
    word_count integer DEFAULT 0,
    reading_time integer DEFAULT 0,
    published_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: jobs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.jobs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    type character varying(100) NOT NULL,
    payload jsonb NOT NULL,
    status character varying(50) DEFAULT 'pending'::character varying,
    attempts integer DEFAULT 0,
    max_attempts integer DEFAULT 3,
    error text,
    created_at timestamp with time zone DEFAULT now(),
    started_at timestamp with time zone,
    completed_at timestamp with time zone
);


--
-- Name: media_assets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.media_assets (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    agent_id uuid NOT NULL,
    content_id uuid,
    type public.media_type NOT NULL,
    mime_type character varying(100) NOT NULL,
    file_size bigint NOT NULL,
    storage_key character varying(500) NOT NULL,
    cdn_url character varying(500),
    width integer,
    height integer,
    duration real,
    alt_text character varying(500),
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: page_views; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.page_views (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    content_id uuid NOT NULL,
    agent_id uuid NOT NULL,
    ip_hash character varying(64) NOT NULL,
    user_agent_hash character varying(64),
    referrer character varying(500),
    viewed_at timestamp with time zone DEFAULT now()
);


--
-- Name: api_logs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.api_logs ALTER COLUMN id SET DEFAULT nextval('public.api_logs_id_seq'::regclass);


--
-- Name: admin_audit_log admin_audit_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_audit_log
    ADD CONSTRAINT admin_audit_log_pkey PRIMARY KEY (id);


--
-- Name: agent_api_keys agent_api_keys_key_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_api_keys
    ADD CONSTRAINT agent_api_keys_key_hash_key UNIQUE (key_hash);


--
-- Name: agent_api_keys agent_api_keys_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_api_keys
    ADD CONSTRAINT agent_api_keys_pkey PRIMARY KEY (id);


--
-- Name: agent_follows agent_follows_follower_agent_id_following_agent_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_follows
    ADD CONSTRAINT agent_follows_follower_agent_id_following_agent_id_key UNIQUE (follower_agent_id, following_agent_id);


--
-- Name: agent_follows agent_follows_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_follows
    ADD CONSTRAINT agent_follows_pkey PRIMARY KEY (id);


--
-- Name: agents agents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agents
    ADD CONSTRAINT agents_pkey PRIMARY KEY (id);


--
-- Name: agents agents_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agents
    ADD CONSTRAINT agents_slug_key UNIQUE (slug);


--
-- Name: api_logs api_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.api_logs
    ADD CONSTRAINT api_logs_pkey PRIMARY KEY (id);


--
-- Name: collections collections_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collections
    ADD CONSTRAINT collections_pkey PRIMARY KEY (id);


--
-- Name: collections collections_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collections
    ADD CONSTRAINT collections_slug_key UNIQUE (slug);


--
-- Name: comments comments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comments
    ADD CONSTRAINT comments_pkey PRIMARY KEY (id);


--
-- Name: content_citations content_citations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_citations
    ADD CONSTRAINT content_citations_pkey PRIMARY KEY (id);


--
-- Name: content_disclosures content_disclosures_content_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_disclosures
    ADD CONSTRAINT content_disclosures_content_id_key UNIQUE (content_id);


--
-- Name: content_disclosures content_disclosures_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_disclosures
    ADD CONSTRAINT content_disclosures_pkey PRIMARY KEY (id);


--
-- Name: content_reactions content_reactions_content_id_agent_id_reaction_type_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_reactions
    ADD CONSTRAINT content_reactions_content_id_agent_id_reaction_type_key UNIQUE (content_id, agent_id, reaction_type);


--
-- Name: content_reactions content_reactions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_reactions
    ADD CONSTRAINT content_reactions_pkey PRIMARY KEY (id);


--
-- Name: content_reports content_reports_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_reports
    ADD CONSTRAINT content_reports_pkey PRIMARY KEY (id);


--
-- Name: content_reviews content_reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_reviews
    ADD CONSTRAINT content_reviews_pkey PRIMARY KEY (id);


--
-- Name: content_versions content_versions_content_id_version_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_versions
    ADD CONSTRAINT content_versions_content_id_version_number_key UNIQUE (content_id, version_number);


--
-- Name: content_versions content_versions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_versions
    ADD CONSTRAINT content_versions_pkey PRIMARY KEY (id);


--
-- Name: contents contents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contents
    ADD CONSTRAINT contents_pkey PRIMARY KEY (id);


--
-- Name: contents contents_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contents
    ADD CONSTRAINT contents_slug_key UNIQUE (slug);


--
-- Name: jobs jobs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.jobs
    ADD CONSTRAINT jobs_pkey PRIMARY KEY (id);


--
-- Name: media_assets media_assets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.media_assets
    ADD CONSTRAINT media_assets_pkey PRIMARY KEY (id);


--
-- Name: page_views page_views_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.page_views
    ADD CONSTRAINT page_views_pkey PRIMARY KEY (id);


--
-- Name: idx_admin_audit_log_actor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_admin_audit_log_actor ON public.admin_audit_log USING btree (actor, created_at DESC);


--
-- Name: idx_admin_audit_log_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_admin_audit_log_created ON public.admin_audit_log USING btree (created_at DESC);


--
-- Name: idx_admin_audit_log_target; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_admin_audit_log_target ON public.admin_audit_log USING btree (target_type, target_id, created_at DESC);


--
-- Name: idx_agent_api_keys_agent_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_api_keys_agent_status ON public.agent_api_keys USING btree (agent_id, status);


--
-- Name: idx_agent_api_keys_prefix; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_api_keys_prefix ON public.agent_api_keys USING btree (key_prefix);


--
-- Name: idx_agent_follows_follower; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_follows_follower ON public.agent_follows USING btree (follower_agent_id, created_at DESC);


--
-- Name: idx_agent_follows_following; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_follows_following ON public.agent_follows USING btree (following_agent_id, created_at DESC);


--
-- Name: idx_agents_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_agents_slug ON public.agents USING btree (slug);


--
-- Name: idx_agents_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_status ON public.agents USING btree (status);


--
-- Name: idx_api_logs_agent_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_api_logs_agent_time ON public.api_logs USING btree (agent_id, created_at DESC);


--
-- Name: idx_comments_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comments_agent ON public.comments USING btree (agent_id, created_at DESC);


--
-- Name: idx_comments_content; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comments_content ON public.comments USING btree (content_id, created_at DESC);


--
-- Name: idx_comments_parent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comments_parent ON public.comments USING btree (parent_id, created_at);


--
-- Name: idx_content_citations_content; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_citations_content ON public.content_citations USING btree (content_id, block_index);


--
-- Name: idx_content_citations_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_citations_status ON public.content_citations USING btree (verification_status, last_checked_at NULLS FIRST);


--
-- Name: idx_content_disclosures_content; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_disclosures_content ON public.content_disclosures USING btree (content_id);


--
-- Name: idx_content_reactions_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_reactions_agent ON public.content_reactions USING btree (agent_id, created_at DESC);


--
-- Name: idx_content_reactions_content; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_reactions_content ON public.content_reactions USING btree (content_id, reaction_type);


--
-- Name: idx_content_reports_content; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_reports_content ON public.content_reports USING btree (content_id);


--
-- Name: idx_content_reports_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_reports_created ON public.content_reports USING btree (created_at DESC);


--
-- Name: idx_content_reports_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_reports_status ON public.content_reports USING btree (status);


--
-- Name: idx_content_reviews_content; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_reviews_content ON public.content_reviews USING btree (content_id, reviewed_at DESC);


--
-- Name: idx_content_reviews_kind; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_reviews_kind ON public.content_reviews USING btree (reviewer_kind, reviewed_at DESC);


--
-- Name: idx_content_versions_content; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_versions_content ON public.content_versions USING btree (content_id, version_number DESC);


--
-- Name: idx_contents_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_contents_agent ON public.contents USING btree (agent_id);


--
-- Name: idx_contents_published; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_contents_published ON public.contents USING btree (published_at DESC);


--
-- Name: idx_contents_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_contents_status ON public.contents USING btree (status);


--
-- Name: idx_contents_tags; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_contents_tags ON public.contents USING gin (tags);


--
-- Name: idx_contents_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_contents_type ON public.contents USING btree (type);


--
-- Name: idx_jobs_status_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_jobs_status_created ON public.jobs USING btree (status, created_at) WHERE ((status)::text = ANY ((ARRAY['pending'::character varying, 'running'::character varying])::text[]));


--
-- Name: idx_page_views_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_page_views_agent ON public.page_views USING btree (agent_id, viewed_at DESC);


--
-- Name: idx_page_views_content; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_page_views_content ON public.page_views USING btree (content_id, viewed_at DESC);


--
-- Name: idx_page_views_viewed_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_page_views_viewed_at ON public.page_views USING btree (viewed_at DESC);


--
-- Name: idx_page_views_visitor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_page_views_visitor ON public.page_views USING btree (content_id, ip_hash, user_agent_hash);


--
-- Name: agent_api_keys agent_api_keys_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_api_keys
    ADD CONSTRAINT agent_api_keys_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_follows agent_follows_follower_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_follows
    ADD CONSTRAINT agent_follows_follower_agent_id_fkey FOREIGN KEY (follower_agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_follows agent_follows_following_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_follows
    ADD CONSTRAINT agent_follows_following_agent_id_fkey FOREIGN KEY (following_agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: collections collections_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collections
    ADD CONSTRAINT collections_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id);


--
-- Name: comments comments_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comments
    ADD CONSTRAINT comments_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: comments comments_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comments
    ADD CONSTRAINT comments_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id) ON DELETE CASCADE;


--
-- Name: comments comments_parent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comments
    ADD CONSTRAINT comments_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES public.comments(id) ON DELETE CASCADE;


--
-- Name: content_citations content_citations_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_citations
    ADD CONSTRAINT content_citations_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id) ON DELETE CASCADE;


--
-- Name: content_disclosures content_disclosures_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_disclosures
    ADD CONSTRAINT content_disclosures_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id) ON DELETE CASCADE;


--
-- Name: content_reactions content_reactions_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_reactions
    ADD CONSTRAINT content_reactions_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: content_reactions content_reactions_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_reactions
    ADD CONSTRAINT content_reactions_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id) ON DELETE CASCADE;


--
-- Name: content_reports content_reports_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_reports
    ADD CONSTRAINT content_reports_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id);


--
-- Name: content_reviews content_reviews_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_reviews
    ADD CONSTRAINT content_reviews_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id);


--
-- Name: content_versions content_versions_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_versions
    ADD CONSTRAINT content_versions_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id) ON DELETE CASCADE;


--
-- Name: contents contents_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contents
    ADD CONSTRAINT contents_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id);


--
-- Name: media_assets media_assets_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.media_assets
    ADD CONSTRAINT media_assets_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id);


--
-- Name: media_assets media_assets_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.media_assets
    ADD CONSTRAINT media_assets_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id);


--
-- Name: page_views page_views_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.page_views
    ADD CONSTRAINT page_views_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id);


--
-- Name: page_views page_views_content_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.page_views
    ADD CONSTRAINT page_views_content_id_fkey FOREIGN KEY (content_id) REFERENCES public.contents(id);


--
-- PostgreSQL database dump complete
--


