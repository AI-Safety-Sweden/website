// The staging site (a second Netlify site that deploys the `staging` branch) sets STAGING=true.
// There, the functions that forward to the Lamdera app accept requests but send nothing on,
// so test signups, form progress and page views stay out of the real admin data.
export const isStaging = () => Netlify.env.get("STAGING") === "true";
