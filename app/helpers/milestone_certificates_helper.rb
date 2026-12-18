# frozen_string_literal: true

module MilestoneCertificatesHelper
  LINKEDIN_SHARE_URL = "https://www.linkedin.com/sharing/share-offsite/"
  LINKEDIN_ADD_TO_PROFILE_URL = "https://www.linkedin.com/profile/add"

  def milestone_certificate_public_url(milestone)
    person_milestone_certificate_url(milestone.teammate.person, milestone)
  end

  def milestone_certificate_linkedin_post_url(milestone)
    "#{LINKEDIN_SHARE_URL}?#{{ url: milestone_certificate_public_url(milestone) }.to_query}"
  end

  # LinkedIn no longer autofills these parameters; the recipient copies fields from the page.
  def milestone_certificate_linkedin_profile_url(context)
    milestone = context.milestone
    params = {
      startTask: "CERTIFICATION_NAME",
      name: context.certificate_name,
      organizationName: context.issuer_name,
      issueYear: milestone.attained_at.year,
      issueMonth: milestone.attained_at.month,
      certUrl: milestone_certificate_public_url(milestone),
      certId: context.credential_id
    }
    "#{LINKEDIN_ADD_TO_PROFILE_URL}?#{params.to_query}"
  end

  def milestone_certificate_share_label(then_action)
    case then_action
    when "copy" then "Make public and copy link"
    when "linkedin_post" then "Make public and post on LinkedIn"
    when "linkedin_profile" then "Make public and add to LinkedIn"
    else "Make public and share"
    end
  end
end
