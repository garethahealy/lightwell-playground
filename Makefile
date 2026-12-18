SKILLS_DIR := .cursor/skills
VENDOR_SKILLS := ./make/vendor-skills.sh

GH_SKILLS_REPO ?= https://github.com/garethahealy/lightwell-skills.git
GH_SKILLS_REF ?= main
GH_SKILLS_SRC := plugins/lightwell/skills

RH_SKILLS_REPO ?= https://github.com/lightwell-experience/lightwell-skills.git
RH_SKILLS_REF ?= main
RH_SKILLS_SRC := .claude/skills
RH_SKILLS_MANIFEST := $(SKILLS_DIR)/.rh-skills-manifest
RH_FETCH_SCRIPT := scripts/fetch_lightwell_packages.py

.PHONY: help skills gh-skills rh-skills
.NOTPARALLEL: skills

help:
	@echo "Targets:"
	@echo "  skills     Vendor gh-skills and rh-skills into $(SKILLS_DIR)"
	@echo "  gh-skills  Vendor garethahealy/lightwell-skills into $(SKILLS_DIR)"
	@echo "  rh-skills  Vendor lightwell-experience skills into $(SKILLS_DIR) and $(RH_FETCH_SCRIPT)"

# gh-skills then rh-skills. .NOTPARALLEL keeps the two trees from updating .cursor/skills together.
skills: gh-skills rh-skills

gh-skills:
	$(VENDOR_SKILLS) gh \
		--repo '$(GH_SKILLS_REPO)' \
		--ref '$(GH_SKILLS_REF)' \
		--src '$(GH_SKILLS_SRC)' \
		--dest '$(SKILLS_DIR)' \
		--peer-manifest '$(RH_SKILLS_MANIFEST)'

rh-skills:
	$(VENDOR_SKILLS) rh \
		--repo '$(RH_SKILLS_REPO)' \
		--ref '$(RH_SKILLS_REF)' \
		--src '$(RH_SKILLS_SRC)' \
		--dest '$(SKILLS_DIR)' \
		--manifest '$(RH_SKILLS_MANIFEST)' \
		--fetch-script '$(RH_FETCH_SCRIPT)'
