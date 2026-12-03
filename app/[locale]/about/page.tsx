import { Suspense } from "react"
import { notFound } from "next/navigation"
import { connection } from "next/server"
import { useTranslations } from "next-intl"
import { getLocale } from "next-intl/server"
import { ArrowUpRight } from "lucide-react"
import Image from "next/image"
import { MissingTranslation } from "@/components/MissingTranslation"
import type { Locale } from "@/i18n/routing"
import { localizedValue } from "@/lib/i18n/localized-key"
import { hasText, type Localized } from "@/lib/i18n/localized-text"
import { DEFAULT_ABOUT_HEADING } from "@/lib/profile/content"
import { profileImagePath } from "@/lib/profile/image"
import {
    getAboutProfile,
    getOrderedLinks,
    type AboutProfile,
    type ProfileLink,
} from "@/lib/profile/queries"

interface LocalizedParagraphsProps {
    content: Localized<string[]>
    paragraphClassName: string
}

function LocalizedParagraphs({ content, paragraphClassName }: LocalizedParagraphsProps) {
    if (!content) return null
    if (content.kind === "missingTranslation") return <MissingTranslation className="text-lg" />

    return (
        <>
            {content.value.map((paragraph, idx) => (
                <p key={idx} className={paragraphClassName}>
                    {paragraph}
                </p>
            ))}
        </>
    )
}

interface HeroSectionProps {
    fullName: string
    heading: string
    intro: Localized<string[]>
    profileImageSrc: string | null
}

function HeroSection({ fullName, heading, intro, profileImageSrc }: HeroSectionProps) {
    const t = useTranslations("About")

    return (
        <section className="max-w-[1440px] mx-auto px-10 md:px-32 pt-24 pb-32">
            <div className="grid grid-cols-1 md:grid-cols-12 gap-8 items-start">
                <div className="md:col-span-6 flex flex-col">
                    <div className="flex flex-col mb-12">
                        <h1 className="font-primary text-[96px] leading-[1] font-normal tracking-tight text-foreground">
                            {fullName}
                        </h1>
                        <h2 className="font-primary text-[96px] leading-[1] font-normal tracking-tight text-muted-foreground italic">
                            {heading}
                        </h2>
                    </div>

                    <div className="max-w-md flex flex-col gap-4">
                        <LocalizedParagraphs
                            content={intro}
                            paragraphClassName="font-body text-lg leading-relaxed text-foreground whitespace-pre-line"
                        />
                    </div>
                </div>

                {profileImageSrc && (
                    <div className="md:col-span-5 md:col-start-8 relative pt-12 md:pt-0">
                        <div
                            className="absolute rounded-full bg-border z-0 max-[1060px]:hidden"
                            style={{
                                width: "280px",
                                height: "280px",
                                opacity: 0.8,
                                left: "-203px",
                                bottom: "0px",
                            }}
                        />
                        <Image
                            src={profileImageSrc}
                            alt={t("portraitAlt", { name: fullName })}
                            width={469}
                            height={703}
                            unoptimized
                            priority
                            className="relative z-10 w-full aspect-[469/703] object-cover rounded-[50px] shadow-sm"
                        />
                    </div>
                )}
            </div>
        </section>
    )
}

interface DetailedBioSectionProps {
    highlight: Localized<string[]>
    body: Localized<string[]>
}

function DetailedBioSection({ highlight, body }: DetailedBioSectionProps) {
    if (!highlight && !body) return null

    return (
        <section className="max-w-[1440px] mx-auto px-10 md:px-32 pt-32 pb-32">
            <div className="grid grid-cols-1 md:grid-cols-12 gap-8 md:gap-16 items-start">
                <div className="md:col-span-5 text-foreground flex flex-col gap-6">
                    <LocalizedParagraphs
                        content={highlight}
                        paragraphClassName="font-primary text-[32px] leading-tight font-normal whitespace-pre-line"
                    />
                </div>

                {body && (
                    <div className="md:col-span-6 md:col-start-7 text-foreground flex flex-col gap-6">
                        <LocalizedParagraphs
                            content={body}
                            paragraphClassName="font-body text-lg leading-relaxed whitespace-pre-line"
                        />
                    </div>
                )}
            </div>
        </section>
    )
}

interface ContactSectionProps {
    email?: string | null
    socialLinks: ProfileLink[]
    paragraphs: Localized<string[]>
}

function ContactSection({ email, socialLinks, paragraphs }: ContactSectionProps) {
    const t = useTranslations("About")

    return (
        <section id="contact" className="max-w-[1440px] mx-auto px-10 md:px-32 pt-16 pb-32">
            <div className="grid grid-cols-1 md:grid-cols-12 gap-8 md:gap-16 items-start">
                <div className="md:col-span-5 flex flex-col gap-6">
                    <h2 className="font-primary text-[40px] md:text-[56px] leading-[1.1] font-normal text-foreground">
                        {t("contactHeading")}
                    </h2>
                    {paragraphs && (
                        <div className="text-muted-foreground font-body text-lg leading-relaxed flex flex-col gap-1">
                            <LocalizedParagraphs
                                content={paragraphs}
                                paragraphClassName="whitespace-pre-line"
                            />
                        </div>
                    )}
                </div>

                <div className="md:col-span-6 md:col-start-7 flex flex-col gap-12 pt-2 md:pt-4">
                    {email && (
                        <div className="flex w-max">
                            <a
                                href={`mailto:${email}`}
                                className="font-body text-[24px] md:text-[28px] text-foreground hover:text-primary transition-colors border-b border-foreground pb-1"
                            >
                                {email}
                            </a>
                        </div>
                    )}

                    {socialLinks.length > 0 && (
                        <div className="flex flex-col gap-4">
                            <span className="font-secondary text-[12px] tracking-widest uppercase text-primary">
                                {t("findMe")}
                            </span>
                            <div className="flex flex-wrap gap-8">
                                {socialLinks.map((link) => (
                                    <a
                                        key={link.linkId}
                                        href={link.url}
                                        target="_blank"
                                        rel="noopener noreferrer"
                                        className="flex items-center gap-1 font-body text-[16px] text-foreground hover:text-primary transition-colors"
                                    >
                                        {link.name}
                                        <ArrowUpRight size={18} />
                                    </a>
                                ))}
                            </div>
                        </div>
                    )}
                </div>
            </div>
        </section>
    )
}

function DecorativeWave() {
    return (
        <svg
            width="821"
            height="184"
            viewBox="0 0 821 184"
            fill="none"
            xmlns="http://www.w3.org/2000/svg"
            className="w-full max-w-[600px] lg:max-w-none h-auto"
        >
            <path
                d="M0.223732 60.3106C146.956 -13.0553 287.018 6.95362 420.41 120.337C553.803 233.721 687.195 193.703 820.588 0.284001"
                stroke="var(--border)"
                strokeWidth="1"
            />
        </svg>
    )
}

export default function AboutPage() {
    return (
        <Suspense fallback={null}>
            <AboutContent />
        </Suspense>
    )
}

async function loadAbout(locale: Locale): Promise<[AboutProfile | null, ProfileLink[]]> {
    try {
        return await Promise.all([getAboutProfile(locale), getOrderedLinks()])
    } catch (error) {
        console.error("Failed to fetch data:", error)
        return [null, []]
    }
}

async function AboutContent() {
    await connection()
    const locale = await getLocale()
    const [profile, socialLinks] = await loadAbout(locale)

    if (!profile) {
        notFound()
    }

    const profileImageSrc = profile.imageHash ? profileImagePath(profile.imageHash) : null
    const heading = hasText(profile.heading)
        ? profile.heading
        : localizedValue(DEFAULT_ABOUT_HEADING, locale)

    return (
        <div className="w-full">
            <HeroSection
                fullName={profile.fullName}
                heading={heading}
                intro={profile.intro}
                profileImageSrc={profileImageSrc}
            />

            <div className="max-w-[1440px] mx-auto px-10 md:px-32 relative z-0">
                <div className="w-full h-px bg-border" />

                <div className="absolute right-0 md:-right-16 top-[-100px] -z-10 hidden md:block">
                    <DecorativeWave />
                </div>
            </div>

            <DetailedBioSection highlight={profile.highlight} body={profile.body} />

            <div className="max-w-[1440px] mx-auto px-10 md:px-32">
                <div className="w-full h-px bg-border" />
            </div>

            <ContactSection
                email={profile.contactEmail}
                socialLinks={socialLinks}
                paragraphs={profile.contact}
            />
        </div>
    )
}
