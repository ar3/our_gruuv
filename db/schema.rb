# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_12_23_090000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "abilities", force: :cascade do |t|
    t.string "name", null: false
    t.text "description", null: false
    t.string "semantic_version", default: "1.0.0", null: false
    t.bigint "company_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "updated_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "milestone_1_description"
    t.text "milestone_2_description"
    t.text "milestone_3_description"
    t.text "milestone_4_description"
    t.text "milestone_5_description"
    t.bigint "department_id"
    t.datetime "deleted_at"
    t.index ["company_id"], name: "index_abilities_on_company_id"
    t.index ["created_by_id"], name: "index_abilities_on_created_by_id"
    t.index ["deleted_at"], name: "index_abilities_on_deleted_at"
    t.index ["department_id"], name: "index_abilities_on_department_id"
    t.index ["name", "company_id"], name: "index_abilities_on_name_and_company_id", unique: true
    t.index ["updated_by_id"], name: "index_abilities_on_updated_by_id"
  end

  create_table "ability_clarity_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.text "output_text"
    t.string "clarity_rating"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "index_ability_clarity_results_on_og_consultation_id", unique: true
  end

  create_table "ability_milestone_calibration_items", force: :cascade do |t|
    t.bigint "ability_milestone_calibration_id", null: false
    t.bigint "ability_id", null: false
    t.integer "employee_rating"
    t.integer "manager_rating"
    t.integer "official_milestone_level"
    t.datetime "awarded_at"
    t.bigint "awarded_by_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "employee_first_rating"
    t.datetime "employee_first_rated_at"
    t.datetime "employee_rating_changed_at"
    t.integer "manager_first_rating"
    t.datetime "manager_first_rated_at"
    t.datetime "manager_rating_changed_at"
    t.index ["ability_id"], name: "index_ability_milestone_calibration_items_on_ability_id"
    t.index ["ability_milestone_calibration_id", "ability_id"], name: "index_ability_ms_calibration_items_on_calibration_and_ability", unique: true
    t.index ["ability_milestone_calibration_id"], name: "index_ability_ms_calibration_items_on_calibration_id"
    t.index ["awarded_by_teammate_id"], name: "index_ability_ms_calibration_items_on_awarded_by"
    t.check_constraint "employee_first_rating IS NULL OR employee_first_rating >= 0 AND employee_first_rating <= 5", name: "ability_ms_calibration_items_employee_first_rating_range"
    t.check_constraint "employee_rating IS NULL OR employee_rating >= 0 AND employee_rating <= 5", name: "ability_ms_calibration_items_employee_rating_range"
    t.check_constraint "manager_first_rating IS NULL OR manager_first_rating >= 0 AND manager_first_rating <= 5", name: "ability_ms_calibration_items_manager_first_rating_range"
    t.check_constraint "manager_rating IS NULL OR manager_rating >= 0 AND manager_rating <= 5", name: "ability_ms_calibration_items_manager_rating_range"
    t.check_constraint "official_milestone_level IS NULL OR official_milestone_level >= 0 AND official_milestone_level <= 5", name: "ability_ms_calibration_items_official_rating_range"
  end

  create_table "ability_milestone_calibrations", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.datetime "employee_completed_at"
    t.datetime "manager_completed_at"
    t.bigint "manager_completed_by_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["manager_completed_by_teammate_id"], name: "index_ability_ms_calibrations_on_manager_completed_by"
    t.index ["teammate_id"], name: "index_ability_milestone_calibrations_on_teammate_id", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "addresses", force: :cascade do |t|
    t.bigint "person_id", null: false
    t.string "address_type", default: "home", null: false
    t.string "street_address"
    t.string "city"
    t.string "state_province"
    t.string "postal_code"
    t.string "country"
    t.boolean "is_primary", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["person_id"], name: "index_addresses_on_person_id"
  end

  create_table "ask_og_messages", force: :cascade do |t|
    t.bigint "ask_og_result_id", null: false
    t.string "role", null: false
    t.text "body", null: false
    t.integer "position", null: false
    t.jsonb "proposed_actions", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ask_og_result_id", "position"], name: "index_ask_og_messages_on_ask_og_result_id_and_position", unique: true
    t.index ["ask_og_result_id"], name: "index_ask_og_messages_on_ask_og_result_id"
  end

  create_table "ask_og_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.string "query", null: false
    t.text "answer_text"
    t.jsonb "proposed_actions", default: [], null: false
    t.jsonb "tool_context", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "confirms_count", default: 0, null: false
    t.index ["og_consultation_id"], name: "index_ask_og_results_on_og_consultation_id", unique: true
  end

  create_table "aspiration_check_ins", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.bigint "aspiration_id", null: false
    t.date "check_in_started_on", null: false
    t.string "employee_rating"
    t.string "manager_rating"
    t.string "official_rating"
    t.text "employee_private_notes"
    t.text "manager_private_notes"
    t.text "shared_notes"
    t.datetime "employee_completed_at"
    t.datetime "manager_completed_at"
    t.bigint "manager_completed_by_id"
    t.bigint "finalized_by_id"
    t.datetime "official_check_in_completed_at"
    t.bigint "maap_snapshot_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "manager_completed_by_teammate_id"
    t.bigint "finalized_by_teammate_id"
    t.datetime "employee_acknowledged_at"
    t.text "employee_acknowledgement_notes"
    t.jsonb "employee_acknowledgement_request_info", default: {}, null: false
    t.index ["aspiration_id"], name: "index_aspiration_check_ins_on_aspiration_id"
    t.index ["check_in_started_on"], name: "index_aspiration_check_ins_on_check_in_started_on"
    t.index ["employee_acknowledged_at"], name: "index_aspiration_check_ins_on_employee_acknowledged_at"
    t.index ["finalized_by_id"], name: "index_aspiration_check_ins_on_finalized_by_id"
    t.index ["finalized_by_teammate_id"], name: "index_aspiration_check_ins_on_finalized_by_teammate_id"
    t.index ["maap_snapshot_id"], name: "index_aspiration_check_ins_on_maap_snapshot_id"
    t.index ["manager_completed_by_id"], name: "index_aspiration_check_ins_on_manager_completed_by_id"
    t.index ["manager_completed_by_teammate_id"], name: "index_aspiration_check_ins_on_manager_completed_by_teammate_id"
    t.index ["teammate_id", "aspiration_id", "official_check_in_completed_at"], name: "index_aspiration_check_ins_on_teammate_aspiration_open"
    t.index ["teammate_id", "aspiration_id"], name: "index_aspiration_check_ins_on_teammate_and_aspiration"
    t.index ["teammate_id"], name: "index_aspiration_check_ins_on_teammate_id"
  end

  create_table "aspiration_expectation_alignment_scores", force: :cascade do |t|
    t.bigint "aspiration_id", null: false
    t.bigint "organization_id", null: false
    t.decimal "score", precision: 5, scale: 1
    t.jsonb "cells", default: [], null: false
    t.integer "check_in_teammate_count", default: 0, null: false
    t.datetime "calculated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["aspiration_id"], name: "index_aspiration_expectation_alignment_scores_on_aspiration_id", unique: true
    t.index ["calculated_at"], name: "index_aspiration_expectation_alignment_scores_on_calculated_at"
    t.index ["organization_id"], name: "idx_on_organization_id_033aad7fc3"
  end

  create_table "aspirations", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.bigint "company_id", null: false
    t.integer "sort_order", default: 999, null: false
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "semantic_version", default: "0.0.1", null: false
    t.bigint "department_id"
    t.index ["company_id", "name"], name: "index_aspirations_on_company_id_and_name", unique: true
    t.index ["company_id"], name: "index_aspirations_on_company_id"
    t.index ["deleted_at"], name: "index_aspirations_on_deleted_at"
    t.index ["department_id"], name: "index_aspirations_on_department_id"
    t.index ["sort_order"], name: "index_aspirations_on_sort_order"
  end

  create_table "assignment_abilities", force: :cascade do |t|
    t.bigint "assignment_id", null: false
    t.bigint "ability_id", null: false
    t.integer "milestone_level", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ability_id"], name: "index_assignment_abilities_on_ability_id"
    t.index ["assignment_id", "ability_id"], name: "index_assignment_abilities_on_assignment_and_ability_unique", unique: true
    t.index ["assignment_id"], name: "index_assignment_abilities_on_assignment_id"
    t.index ["milestone_level"], name: "index_assignment_abilities_on_milestone_level"
  end

  create_table "assignment_check_ins", force: :cascade do |t|
    t.date "check_in_started_on", null: false
    t.integer "actual_energy_percentage"
    t.string "employee_rating"
    t.string "manager_rating"
    t.string "official_rating"
    t.text "employee_private_notes"
    t.text "manager_private_notes"
    t.text "shared_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "assignment_id", null: false
    t.datetime "employee_completed_at"
    t.datetime "manager_completed_at"
    t.datetime "official_check_in_completed_at"
    t.integer "manager_completed_by_id"
    t.integer "finalized_by_id"
    t.bigint "teammate_id"
    t.bigint "maap_snapshot_id"
    t.bigint "manager_completed_by_teammate_id"
    t.bigint "finalized_by_teammate_id"
    t.datetime "employee_acknowledged_at"
    t.text "employee_acknowledgement_notes"
    t.jsonb "employee_acknowledgement_request_info", default: {}, null: false
    t.index ["assignment_id", "check_in_started_on"], name: "idx_on_assignment_id_check_in_started_on_9b32849637"
    t.index ["assignment_id"], name: "index_assignment_check_ins_on_assignment_id"
    t.index ["employee_acknowledged_at"], name: "index_assignment_check_ins_on_employee_acknowledged_at"
    t.index ["employee_completed_at"], name: "index_assignment_check_ins_on_employee_completed_at"
    t.index ["finalized_by_id"], name: "index_assignment_check_ins_on_finalized_by_id"
    t.index ["finalized_by_teammate_id"], name: "index_assignment_check_ins_on_finalized_by_teammate_id"
    t.index ["maap_snapshot_id"], name: "index_assignment_check_ins_on_maap_snapshot_id"
    t.index ["manager_completed_at"], name: "index_assignment_check_ins_on_manager_completed_at"
    t.index ["manager_completed_by_id"], name: "index_assignment_check_ins_on_manager_completed_by_id"
    t.index ["manager_completed_by_teammate_id"], name: "index_assignment_check_ins_on_manager_completed_by_teammate_id"
    t.index ["official_check_in_completed_at"], name: "index_assignment_check_ins_on_official_check_in_completed_at"
    t.index ["teammate_id", "assignment_id"], name: "index_assignment_check_ins_on_teammate_and_assignment"
    t.index ["teammate_id"], name: "index_assignment_check_ins_on_teammate_id"
    t.check_constraint "actual_energy_percentage IS NULL OR actual_energy_percentage >= 0 AND actual_energy_percentage <= 100", name: "check_actual_energy_percentage_range"
  end

  create_table "assignment_clarity_recommendation_acceptances", force: :cascade do |t|
    t.bigint "assignment_clarity_result_id", null: false
    t.string "recommendation_id", null: false
    t.bigint "teammate_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignment_clarity_result_id", "recommendation_id"], name: "index_assign_clarity_rec_acceptances_on_result_and_rec", unique: true
    t.index ["assignment_clarity_result_id"], name: "index_assign_clarity_rec_acceptances_on_result_id"
    t.index ["teammate_id"], name: "index_assign_clarity_rec_acceptances_on_teammate_id"
  end

  create_table "assignment_clarity_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.text "output_text"
    t.string "clarity_rating"
    t.integer "clarity_score"
    t.jsonb "clarity_recommendations", default: [], null: false
    t.text "consult_focus"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "index_assignment_clarity_results_on_og_consultation_id", unique: true
  end

  create_table "assignment_expectation_alignment_scores", force: :cascade do |t|
    t.bigint "assignment_id", null: false
    t.bigint "organization_id", null: false
    t.decimal "score", precision: 5, scale: 1
    t.jsonb "cells", default: [], null: false
    t.integer "check_in_teammate_count", default: 0, null: false
    t.integer "survey_respondent_count", default: 0, null: false
    t.datetime "calculated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignment_id"], name: "index_assignment_expectation_alignment_scores_on_assignment_id", unique: true
    t.index ["calculated_at"], name: "index_assignment_expectation_alignment_scores_on_calculated_at"
    t.index ["organization_id"], name: "idx_on_organization_id_3e38b346b5"
  end

  create_table "assignment_flow_memberships", force: :cascade do |t|
    t.bigint "assignment_flow_id", null: false
    t.bigint "assignment_id", null: false
    t.integer "placement", null: false
    t.bigint "added_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "group_name"
    t.index ["added_by_id"], name: "index_assignment_flow_memberships_on_added_by_id"
    t.index ["assignment_flow_id", "assignment_id"], name: "idx_afm_flow_assignment_unique", unique: true
    t.index ["assignment_flow_id", "placement"], name: "idx_afm_flow_placement"
    t.index ["assignment_flow_id"], name: "index_assignment_flow_memberships_on_assignment_flow_id"
    t.index ["assignment_id"], name: "index_assignment_flow_memberships_on_assignment_id"
  end

  create_table "assignment_flows", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "company_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "updated_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "name"], name: "index_assignment_flows_on_company_id_and_name", unique: true
    t.index ["company_id"], name: "index_assignment_flows_on_company_id"
    t.index ["created_by_id"], name: "index_assignment_flows_on_created_by_id"
    t.index ["updated_by_id"], name: "index_assignment_flows_on_updated_by_id"
  end

  create_table "assignment_outcomes", force: :cascade do |t|
    t.text "description"
    t.bigint "assignment_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "outcome_type"
    t.string "progress_report_url"
    t.string "management_relationship_filter"
    t.string "team_relationship_filter"
    t.string "consumer_assignment_filter"
    t.index ["assignment_id"], name: "index_assignment_outcomes_on_assignment_id"
  end

  create_table "assignment_supply_relationships", force: :cascade do |t|
    t.bigint "supplier_assignment_id", null: false
    t.bigint "consumer_assignment_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["consumer_assignment_id"], name: "idx_on_consumer_assignment_id_792c1cb225"
    t.index ["supplier_assignment_id", "consumer_assignment_id"], name: "index_assignment_supply_relationships_on_supplier_and_consumer", unique: true
    t.index ["supplier_assignment_id"], name: "idx_on_supplier_assignment_id_815beca5be"
    t.check_constraint "supplier_assignment_id <> consumer_assignment_id", name: "check_no_self_referential_supply_relationships"
  end

  create_table "assignment_survey_responses", force: :cascade do |t|
    t.bigint "assignment_id", null: false
    t.string "assignment_source", null: false
    t.string "snapshot_title", null: false
    t.text "snapshot_tagline"
    t.text "snapshot_required_activities"
    t.jsonb "snapshot_outcomes", default: [], null: false
    t.integer "understandable_rating"
    t.integer "possible_rating"
    t.integer "relevant_rating"
    t.text "comment"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "personal_alignment"
    t.bigint "teammate_id", null: false
    t.bigint "organization_id", null: false
    t.datetime "submitted_at"
    t.bigint "source_assignment_check_in_id"
    t.index ["assignment_id"], name: "index_assignment_survey_responses_on_assignment_id"
    t.index ["organization_id", "teammate_id", "submitted_at"], name: "idx_asr_org_teammate_submitted"
    t.index ["organization_id"], name: "index_assignment_survey_responses_on_organization_id"
    t.index ["source_assignment_check_in_id"], name: "idx_asr_unique_source_assignment_check_in", unique: true, where: "(source_assignment_check_in_id IS NOT NULL)"
    t.index ["teammate_id", "assignment_id"], name: "idx_asr_one_in_progress_per_assignment", unique: true, where: "(submitted_at IS NULL)"
    t.index ["teammate_id"], name: "index_assignment_survey_responses_on_teammate_id"
    t.check_constraint "assignment_source::text = ANY (ARRAY['active'::character varying::text, 'required'::character varying::text, 'active_and_required'::character varying::text])", name: "assignment_survey_responses_source_check"
    t.check_constraint "personal_alignment IS NULL OR (personal_alignment::text = ANY (ARRAY['love'::character varying::text, 'like'::character varying::text, 'neutral'::character varying::text, 'prefer_not'::character varying::text, 'only_if_necessary'::character varying::text]))", name: "assignment_survey_responses_personal_alignment_check"
    t.check_constraint "possible_rating >= 1 AND possible_rating <= 6", name: "assignment_survey_responses_possible_rating_check"
    t.check_constraint "relevant_rating >= 1 AND relevant_rating <= 6", name: "assignment_survey_responses_relevant_rating_check"
    t.check_constraint "understandable_rating >= 1 AND understandable_rating <= 6", name: "assignment_survey_responses_understandable_rating_check"
  end

  create_table "assignment_tenures", force: :cascade do |t|
    t.bigint "assignment_id", null: false
    t.date "started_at", null: false
    t.date "ended_at"
    t.integer "anticipated_energy_percentage"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "teammate_id", null: false
    t.string "official_rating"
    t.index ["assignment_id"], name: "index_assignment_tenures_on_assignment_id"
    t.index ["teammate_id"], name: "index_assignment_tenures_on_teammate_id"
    t.check_constraint "anticipated_energy_percentage IS NULL OR anticipated_energy_percentage >= 0 AND anticipated_energy_percentage <= 100", name: "check_anticipated_energy_percentage_range"
  end

  create_table "assignments", force: :cascade do |t|
    t.string "title"
    t.text "tagline"
    t.text "required_activities"
    t.text "handbook"
    t.bigint "company_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "department_id"
    t.string "semantic_version", default: "0.0.1", null: false
    t.datetime "deleted_at"
    t.text "outcomes_audit_snapshot"
    t.index ["company_id"], name: "index_assignments_on_company_id"
    t.index ["deleted_at"], name: "index_assignments_on_deleted_at"
    t.index ["department_id"], name: "index_assignments_on_department_id"
  end

  create_table "billing_invoices", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "status", default: "open", null: false
    t.string "cadence", null: false
    t.date "period_starts_on", null: false
    t.date "period_ends_on", null: false
    t.date "due_on", null: false
    t.decimal "pepm", precision: 10, scale: 2, null: false
    t.integer "teammate_count", default: 0, null: false
    t.decimal "amount_due", precision: 12, scale: 2, null: false
    t.decimal "value_delivered_total", precision: 12, scale: 2
    t.decimal "value_based_pepm", precision: 10, scale: 2
    t.datetime "paid_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "due_on"], name: "index_billing_invoices_on_organization_id_and_due_on", unique: true
    t.index ["organization_id", "status"], name: "index_billing_invoices_on_organization_id_and_status"
    t.index ["organization_id"], name: "index_billing_invoices_on_organization_id"
  end

  create_table "blocks", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.string "uuid", null: false
    t.string "block_type", default: "text", null: false
    t.integer "position", default: 1, null: false
    t.text "content"
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "discarded_at"
    t.index ["discarded_at"], name: "index_blocks_on_discarded_at"
    t.index ["document_id", "position"], name: "index_blocks_on_document_id_and_position"
    t.index ["document_id"], name: "index_blocks_on_document_id"
    t.index ["uuid"], name: "index_blocks_on_uuid", unique: true
  end

  create_table "bulk_downloads", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.bigint "downloaded_by_id", null: false
    t.string "download_type", null: false
    t.string "s3_key", null: false
    t.string "s3_url", null: false
    t.string "filename", null: false
    t.bigint "file_size"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id"], name: "index_bulk_downloads_on_company_id"
    t.index ["created_at"], name: "index_bulk_downloads_on_created_at"
    t.index ["download_type"], name: "index_bulk_downloads_on_download_type"
    t.index ["downloaded_by_id"], name: "index_bulk_downloads_on_downloaded_by_id"
  end

  create_table "bulk_sync_events", force: :cascade do |t|
    t.text "source_contents"
    t.jsonb "preview_actions", default: {}
    t.bigint "creator_id", null: false
    t.bigint "initiator_id", null: false
    t.datetime "attempted_at"
    t.string "status", default: "preview", null: false
    t.jsonb "results", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "organization_id", null: false
    t.string "filename"
    t.string "type"
    t.jsonb "source_data", default: {}
    t.index ["created_at"], name: "index_bulk_sync_events_on_created_at"
    t.index ["creator_id"], name: "index_bulk_sync_events_on_creator_id"
    t.index ["initiator_id"], name: "index_bulk_sync_events_on_initiator_id"
    t.index ["organization_id"], name: "index_bulk_sync_events_on_organization_id"
    t.index ["status"], name: "index_bulk_sync_events_on_status"
  end

  create_table "change_logs", force: :cascade do |t|
    t.date "launched_on"
    t.string "image_url"
    t.text "description"
    t.string "change_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "check_in_completion_notification_batches", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.datetime "hour_marker", null: false
    t.bigint "employee_teammate_id", null: false
    t.bigint "manager_teammate_id", null: false
    t.bigint "action_taker_teammate_id", null: false
    t.bigint "notification_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["action_taker_teammate_id"], name: "idx_on_action_taker_teammate_id_d08d97beda"
    t.index ["employee_teammate_id"], name: "idx_on_employee_teammate_id_7d818a902f"
    t.index ["manager_teammate_id"], name: "idx_on_manager_teammate_id_75daada4ee"
    t.index ["notification_id"], name: "idx_on_notification_id_0b2ce78a91"
    t.index ["organization_id", "hour_marker", "employee_teammate_id", "manager_teammate_id", "action_taker_teammate_id"], name: "idx_check_in_completion_batches_unique_key", unique: true
    t.index ["organization_id"], name: "idx_on_organization_id_8c776f246c"
  end

  create_table "check_in_period_brief_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.text "output_text"
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "index_check_in_period_brief_results_on_og_consultation_id", unique: true
  end

  create_table "clarity_album_documents", force: :cascade do |t|
    t.bigint "clarity_album_id", null: false
    t.bigint "document_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["clarity_album_id", "document_id"], name: "index_clarity_album_documents_unique", unique: true
    t.index ["clarity_album_id"], name: "index_clarity_album_documents_on_clarity_album_id"
    t.index ["document_id"], name: "index_clarity_album_documents_on_document_id"
  end

  create_table "clarity_albums", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "parent_album_id"
    t.string "name", null: false
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "organization_id, COALESCE(parent_album_id, (0)::bigint), lower(btrim((name)::text))", name: "index_clarity_albums_on_active_parent_name", unique: true, where: "(deleted_at IS NULL)"
    t.index ["organization_id", "deleted_at"], name: "index_clarity_albums_on_organization_id_and_deleted_at"
    t.index ["organization_id", "parent_album_id"], name: "index_clarity_albums_on_organization_id_and_parent_album_id"
    t.index ["organization_id"], name: "index_clarity_albums_on_organization_id"
    t.index ["parent_album_id"], name: "index_clarity_albums_on_parent_album_id"
  end

  create_table "comments", force: :cascade do |t|
    t.string "commentable_type", null: false
    t.bigint "commentable_id", null: false
    t.bigint "organization_id", null: false
    t.text "body", null: false
    t.bigint "creator_id", null: false
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "slack_message_id"
    t.bigint "position_suggestion_id"
    t.string "suggestion_thread_subject_type"
    t.bigint "suggestion_thread_subject_id"
    t.index ["commentable_type", "commentable_id"], name: "index_comments_on_commentable"
    t.index ["commentable_type", "commentable_id"], name: "index_comments_on_commentable_type_and_commentable_id"
    t.index ["creator_id"], name: "index_comments_on_creator_id"
    t.index ["organization_id"], name: "index_comments_on_organization_id"
    t.index ["position_suggestion_id"], name: "index_comments_on_position_suggestion_id"
    t.index ["resolved_at"], name: "index_comments_on_resolved_at"
    t.index ["suggestion_thread_subject_type", "suggestion_thread_subject_id"], name: "index_comments_on_suggestion_thread_subject"
  end

  create_table "company_label_preferences", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "label_key", null: false
    t.text "label_value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "label_key"], name: "index_company_label_preferences_on_company_id_and_label_key", unique: true
    t.index ["company_id"], name: "index_company_label_preferences_on_company_id"
  end

  create_table "cytoscape_graph_layouts", force: :cascade do |t|
    t.string "layoutable_type", null: false
    t.bigint "layoutable_id", null: false
    t.string "graph_kind", null: false
    t.jsonb "positions", default: {}, null: false
    t.string "node_fingerprint"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["layoutable_type", "layoutable_id", "graph_kind"], name: "index_cytoscape_graph_layouts_on_layoutable_and_kind", unique: true
    t.index ["layoutable_type", "layoutable_id"], name: "index_cytoscape_graph_layouts_on_layoutable"
  end

  create_table "debug_responses", force: :cascade do |t|
    t.jsonb "request"
    t.jsonb "response"
    t.string "responseable_type", null: false
    t.bigint "responseable_id", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["responseable_type", "responseable_id"], name: "index_debug_responses_on_responseable"
  end

  create_table "departments", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.bigint "parent_department_id"
    t.string "name", null: false
    t.bigint "migrate_from_organization_id"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "minor_1_position_eligibility_requirement_id"
    t.bigint "minor_2_position_eligibility_requirement_id"
    t.bigint "minor_3_position_eligibility_requirement_id"
    t.index ["company_id"], name: "index_departments_on_company_id"
    t.index ["deleted_at"], name: "index_departments_on_deleted_at"
    t.index ["migrate_from_organization_id"], name: "index_departments_on_migrate_from_organization_id", unique: true
    t.index ["minor_1_position_eligibility_requirement_id"], name: "idx_on_minor_1_position_eligibility_requirement_id_d7457b9170"
    t.index ["minor_2_position_eligibility_requirement_id"], name: "idx_on_minor_2_position_eligibility_requirement_id_bb818898ae"
    t.index ["minor_3_position_eligibility_requirement_id"], name: "idx_on_minor_3_position_eligibility_requirement_id_efcbcebcad"
    t.index ["parent_department_id"], name: "index_departments_on_parent_department_id"
  end

  create_table "document_draft_adopt_outcomes", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.bigint "author_teammate_id", null: false
    t.bigint "publisher_teammate_id", null: false
    t.jsonb "decisions", default: {}, null: false
    t.boolean "reverified", default: false, null: false
    t.datetime "published_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_teammate_id"], name: "index_document_draft_adopt_outcomes_on_author"
    t.index ["author_teammate_id"], name: "index_document_draft_adopt_outcomes_on_author_teammate_id"
    t.index ["document_id", "published_at"], name: "index_document_draft_adopt_outcomes_on_doc_and_published"
    t.index ["document_id"], name: "index_document_draft_adopt_outcomes_on_document_id"
    t.index ["publisher_teammate_id"], name: "index_document_draft_adopt_outcomes_on_publisher_teammate_id"
  end

  create_table "document_drafts", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.bigint "company_teammate_id", null: false
    t.jsonb "blocks_json", default: [], null: false
    t.text "rendered_html"
    t.string "title"
    t.string "kind"
    t.string "owner_key"
    t.datetime "base_published_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "dirty", default: false, null: false
    t.string "viewer_key"
    t.index ["document_id", "company_teammate_id"], name: "index_document_drafts_on_document_and_teammate", unique: true
    t.index ["document_id", "dirty"], name: "index_document_drafts_on_document_and_dirty"
    t.index ["document_id"], name: "index_document_drafts_on_document_id"
  end

  create_table "document_links", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.string "linkable_type", null: false
    t.bigint "linkable_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["document_id", "linkable_type", "linkable_id"], name: "index_document_links_on_document_and_linkable", unique: true
    t.index ["document_id"], name: "index_document_links_on_document_id"
    t.index ["linkable_type", "linkable_id"], name: "index_document_links_on_linkable_type_and_linkable_id"
  end

  create_table "document_reactions", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.bigint "company_teammate_id", null: false
    t.string "helpfulness", null: false
    t.string "trustworthiness", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id"], name: "index_document_reactions_on_company_teammate_id"
    t.index ["document_id", "company_teammate_id"], name: "idx_on_document_id_company_teammate_id_a9cfc0c072"
    t.index ["document_id", "created_at"], name: "index_document_reactions_on_document_id_and_created_at"
    t.index ["document_id"], name: "index_document_reactions_on_document_id"
  end

  create_table "documents", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "title", null: false
    t.string "kind", default: "handbook", null: false
    t.string "owner_type", null: false
    t.bigint "owner_id", null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.datetime "verified_at"
    t.text "rendered_html"
    t.string "viewer_type"
    t.bigint "viewer_id"
    t.boolean "viewer_public", default: false, null: false
    t.bigint "author_teammate_id"
    t.string "source_system"
    t.string "source_id"
    t.string "source_url"
    t.index ["author_teammate_id"], name: "index_documents_on_author_teammate_id"
    t.index ["deleted_at"], name: "index_documents_on_deleted_at"
    t.index ["kind"], name: "index_documents_on_kind"
    t.index ["organization_id", "source_system", "source_id"], name: "index_documents_on_unarchived_source_identity", unique: true, where: "((deleted_at IS NULL) AND (source_system IS NOT NULL) AND (source_id IS NOT NULL))"
    t.index ["organization_id", "title"], name: "index_documents_on_organization_id_and_title"
    t.index ["organization_id"], name: "index_documents_on_organization_id"
    t.index ["owner_type", "owner_id"], name: "index_documents_on_owner_type_and_owner_id"
    t.index ["verified_at"], name: "index_documents_on_verified_at"
    t.index ["viewer_public"], name: "index_documents_on_viewer_public"
    t.index ["viewer_type", "viewer_id"], name: "index_documents_on_viewer_type_and_viewer_id"
  end

  create_table "employment_tenures", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.bigint "position_id", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "employment_change_notes"
    t.bigint "seat_id"
    t.bigint "teammate_id"
    t.string "employment_type", default: "full_time"
    t.integer "official_position_rating"
    t.bigint "manager_teammate_id"
    t.index ["company_id"], name: "index_employment_tenures_on_company_id"
    t.index ["manager_teammate_id"], name: "index_employment_tenures_on_manager_teammate_id"
    t.index ["position_id"], name: "index_employment_tenures_on_position_id"
    t.index ["seat_id"], name: "index_employment_tenures_on_seat_id"
    t.index ["teammate_id"], name: "index_employment_tenures_on_teammate_id"
    t.check_constraint "official_position_rating IS NULL OR official_position_rating >= '-3'::integer AND official_position_rating <= 3", name: "valid_position_rating_range"
  end

  create_table "engagement_health_statuses", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.bigint "organization_id", null: false
    t.string "level", null: false
    t.string "category", null: false
    t.string "entity_type"
    t.bigint "entity_id"
    t.string "status", null: false
    t.jsonb "inputs", default: {}, null: false
    t.datetime "computed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id"], name: "index_engagement_health_statuses_on_organization_id"
    t.index ["teammate_id", "category", "level"], name: "index_engagement_health_statuses_on_teammate_category_level"
    t.index ["teammate_id", "organization_id"], name: "index_engagement_health_statuses_on_teammate_and_organization"
    t.index ["teammate_id"], name: "index_engagement_health_statuses_on_teammate_id"
  end

  create_table "engagement_health_weekly_rollups", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.bigint "organization_id", null: false
    t.date "week_ending_on", null: false
    t.string "category", null: false
    t.string "status", null: false
    t.datetime "computed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "week_ending_on"], name: "index_eh_weekly_rollups_on_organization_and_week"
    t.index ["organization_id"], name: "index_engagement_health_weekly_rollups_on_organization_id"
    t.index ["teammate_id", "organization_id", "week_ending_on", "category"], name: "index_eh_weekly_rollups_on_teammate_org_week_category", unique: true
    t.index ["teammate_id"], name: "index_engagement_health_weekly_rollups_on_teammate_id"
  end

  create_table "enm_assessments", force: :cascade do |t|
    t.string "code", limit: 8, null: false
    t.jsonb "phase_1_data", default: {}
    t.jsonb "phase_2_data", default: {}
    t.jsonb "phase_3_data", default: {}
    t.string "macro_category", limit: 1
    t.string "readiness", limit: 1
    t.string "style", limit: 1
    t.string "full_code", limit: 5
    t.integer "completed_phase", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_enm_assessments_on_code", unique: true
    t.index ["completed_phase"], name: "index_enm_assessments_on_completed_phase"
    t.index ["full_code"], name: "index_enm_assessments_on_full_code"
    t.index ["macro_category"], name: "index_enm_assessments_on_macro_category"
  end

  create_table "enm_partnerships", force: :cascade do |t|
    t.string "code", limit: 8, null: false
    t.jsonb "assessment_codes", default: []
    t.jsonb "compatibility_analysis", default: {}
    t.string "relationship_type", limit: 1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assessment_codes"], name: "index_enm_partnerships_on_assessment_codes", using: :gin
    t.index ["code"], name: "index_enm_partnerships_on_code", unique: true
    t.index ["relationship_type"], name: "index_enm_partnerships_on_relationship_type"
  end

  create_table "external_project_caches", force: :cascade do |t|
    t.string "cacheable_type", null: false
    t.bigint "cacheable_id", null: false
    t.string "source", null: false
    t.string "external_project_id", null: false
    t.string "external_project_url"
    t.jsonb "sections_data", default: {}
    t.jsonb "items_data", default: {}
    t.boolean "has_more_items", default: false
    t.datetime "last_synced_at"
    t.bigint "last_synced_by_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "sync_status"
    t.string "sync_error_type"
    t.text "sync_error"
    t.datetime "sync_started_at"
    t.index ["cacheable_type", "cacheable_id", "source"], name: "index_external_project_caches_on_cacheable_and_source", unique: true
    t.index ["cacheable_type", "cacheable_id"], name: "index_external_project_caches_on_cacheable"
    t.index ["external_project_id"], name: "index_external_project_caches_on_external_project_id"
    t.index ["last_synced_by_teammate_id"], name: "index_external_project_caches_on_last_synced_by_teammate_id"
    t.index ["source", "last_synced_at"], name: "index_external_project_caches_on_source_and_synced_at"
    t.index ["source"], name: "index_external_project_caches_on_source"
    t.index ["sync_status"], name: "index_external_project_caches_on_sync_status"
  end

  create_table "external_references", force: :cascade do |t|
    t.string "referable_type", null: false
    t.bigint "referable_id", null: false
    t.string "url"
    t.jsonb "source_data"
    t.datetime "last_synced_at"
    t.string "reference_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["referable_type", "referable_id", "reference_type"], name: "index_external_references_on_referable_and_type"
    t.index ["referable_type", "referable_id"], name: "index_external_references_on_referable"
  end

  create_table "feedback_request_question_clarity_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.text "output_text"
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "idx_on_og_consultation_id_2b7a3561eb", unique: true
  end

  create_table "feedback_request_questions", force: :cascade do |t|
    t.bigint "feedback_request_id", null: false
    t.text "question_text", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "rateable_type"
    t.bigint "rateable_id"
    t.index ["feedback_request_id", "position"], name: "index_feedback_request_questions_on_request_and_position", unique: true
    t.index ["feedback_request_id"], name: "index_feedback_request_questions_on_feedback_request_id"
    t.index ["position"], name: "index_feedback_request_questions_on_position"
    t.index ["rateable_type", "rateable_id"], name: "index_feedback_request_questions_on_rateable"
  end

  create_table "feedback_request_responders", force: :cascade do |t|
    t.bigint "feedback_request_id", null: false
    t.bigint "teammate_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "completed_at"
    t.index ["feedback_request_id", "teammate_id"], name: "index_feedback_request_responders_on_request_and_teammate", unique: true
    t.index ["feedback_request_id"], name: "index_feedback_request_responders_on_feedback_request_id"
    t.index ["teammate_id"], name: "index_feedback_request_responders_on_teammate_id"
  end

  create_table "feedback_requests", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.bigint "requestor_teammate_id"
    t.bigint "subject_of_feedback_teammate_id", null: false
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "subject_line"
    t.string "system_offer_key"
    t.string "audience", default: "organization", null: false
    t.string "public_answer_token", null: false
    t.index ["company_id", "subject_of_feedback_teammate_id", "system_offer_key"], name: "index_feedback_requests_on_system_offer_key_unique", unique: true, where: "((system_offer_key IS NOT NULL) AND (deleted_at IS NULL))"
    t.index ["company_id"], name: "index_feedback_requests_on_company_id"
    t.index ["deleted_at"], name: "index_feedback_requests_on_deleted_at"
    t.index ["public_answer_token"], name: "index_feedback_requests_on_public_answer_token", unique: true
    t.index ["requestor_teammate_id"], name: "index_feedback_requests_on_requestor_teammate_id"
    t.index ["subject_of_feedback_teammate_id"], name: "index_feedback_requests_on_subject_of_feedback_teammate_id"
  end

  create_table "goal_associations", force: :cascade do |t|
    t.bigint "goal_id", null: false
    t.string "associable_type", null: false
    t.bigint "associable_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["associable_type", "associable_id"], name: "index_goal_associations_on_associable"
    t.index ["goal_id", "associable_type", "associable_id"], name: "index_goal_associations_on_goal_and_associable", unique: true
    t.index ["goal_id"], name: "index_goal_associations_on_goal_id"
  end

  create_table "goal_check_ins", force: :cascade do |t|
    t.bigint "goal_id", null: false
    t.date "check_in_week_start", null: false
    t.integer "confidence_percentage", null: false
    t.text "confidence_reason"
    t.bigint "confidence_reporter_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["check_in_week_start"], name: "index_goal_check_ins_on_check_in_week_start"
    t.index ["confidence_reporter_id"], name: "index_goal_check_ins_on_confidence_reporter_id"
    t.index ["goal_id", "check_in_week_start"], name: "index_goal_check_ins_on_goal_and_week", unique: true
    t.index ["goal_id"], name: "index_goal_check_ins_on_goal_id"
  end

  create_table "goal_linked_works", force: :cascade do |t|
    t.bigint "goal_id", null: false
    t.string "source", null: false
    t.string "object_type", null: false
    t.string "external_id", null: false
    t.string "url"
    t.string "title", null: false
    t.string "assignee_name"
    t.date "due_on"
    t.boolean "completed", default: false, null: false
    t.datetime "last_synced_at"
    t.text "last_sync_error"
    t.bigint "linked_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "parent_external_id"
    t.index ["goal_id", "source", "object_type", "external_id"], name: "index_goal_linked_works_on_goal_and_external_object", unique: true
    t.index ["goal_id"], name: "index_goal_linked_works_on_goal_id"
    t.index ["linked_by_id"], name: "index_goal_linked_works_on_linked_by_id"
    t.index ["source", "external_id"], name: "index_goal_linked_works_on_source_and_external_id"
    t.index ["source", "parent_external_id"], name: "index_goal_linked_works_on_source_and_parent_external_id"
  end

  create_table "goal_links", force: :cascade do |t|
    t.bigint "parent_id", null: false
    t.bigint "child_id", null: false
    t.jsonb "metadata"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["child_id"], name: "index_goal_links_on_child_id"
    t.index ["parent_id", "child_id"], name: "index_goal_links_unique", unique: true
    t.index ["parent_id"], name: "index_goal_links_on_parent_id"
  end

  create_table "goals", force: :cascade do |t|
    t.string "owner_type", null: false
    t.bigint "owner_id", null: false
    t.bigint "creator_id", null: false
    t.string "title", null: false
    t.text "description"
    t.string "goal_type", null: false
    t.date "earliest_target_date"
    t.date "latest_target_date"
    t.date "most_likely_target_date"
    t.string "privacy_level", null: false
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "became_top_priority"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "company_id", null: false
    t.string "initial_confidence", default: "stretch"
    t.string "edit_check_in_permission", default: "anyone_who_can_view", null: false
    t.decimal "outcome_baseline", precision: 12, scale: 4
    t.decimal "outcome_commit", precision: 12, scale: 4
    t.decimal "outcome_stretch", precision: 12, scale: 4
    t.decimal "outcome_transform", precision: 12, scale: 4
    t.string "outcome_unit"
    t.string "progressive_current_aim"
    t.datetime "outcome_fields_manually_edited_at"
    t.text "og3_default_check_result"
    t.index ["company_id"], name: "index_goals_on_company_id"
    t.index ["completed_at"], name: "index_goals_on_completed_at"
    t.index ["creator_id"], name: "index_goals_on_creator_id"
    t.index ["deleted_at"], name: "index_goals_on_deleted_at"
    t.index ["earliest_target_date"], name: "index_goals_on_earliest_target_date"
    t.index ["edit_check_in_permission"], name: "index_goals_on_edit_check_in_permission"
    t.index ["goal_type"], name: "index_goals_on_goal_type"
    t.index ["initial_confidence"], name: "index_goals_on_initial_confidence"
    t.index ["latest_target_date"], name: "index_goals_on_latest_target_date"
    t.index ["most_likely_target_date"], name: "index_goals_on_most_likely_target_date"
    t.index ["owner_type", "owner_id"], name: "index_goals_on_owner_type_and_owner_id"
    t.index ["privacy_level"], name: "index_goals_on_privacy_level"
    t.index ["started_at"], name: "index_goals_on_started_at"
  end

  create_table "huddle_feedbacks", force: :cascade do |t|
    t.bigint "huddle_id", null: false
    t.integer "informed_rating"
    t.integer "connected_rating"
    t.integer "goals_rating"
    t.integer "valuable_rating"
    t.string "personal_conflict_style"
    t.string "team_conflict_style"
    t.text "appreciation"
    t.text "change_suggestion"
    t.text "private_department_head"
    t.text "private_facilitator"
    t.boolean "anonymous"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "teammate_id"
    t.index ["huddle_id"], name: "index_huddle_feedbacks_on_huddle_id"
    t.index ["teammate_id"], name: "index_huddle_feedbacks_on_teammate_id"
  end

  create_table "huddle_participants", force: :cascade do |t|
    t.bigint "huddle_id", null: false
    t.string "role"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "teammate_id"
    t.index ["huddle_id"], name: "index_huddle_participants_on_huddle_id"
    t.index ["teammate_id"], name: "index_huddle_participants_on_teammate_id"
  end

  create_table "huddles", force: :cascade do |t|
    t.datetime "started_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "expires_at", default: -> { "(CURRENT_TIMESTAMP + 'PT24H'::interval)" }, null: false
    t.bigint "team_id"
    t.index ["expires_at"], name: "index_huddles_on_expires_at"
    t.index ["team_id"], name: "index_huddles_on_team_id"
  end

  create_table "incoming_webhooks", force: :cascade do |t|
    t.string "provider"
    t.string "event_type"
    t.string "status"
    t.jsonb "payload"
    t.jsonb "headers"
    t.bigint "organization_id"
    t.text "error_message"
    t.datetime "processed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "resultable_type"
    t.bigint "resultable_id"
    t.text "cached_slack_message_text"
    t.index ["resultable_type", "resultable_id"], name: "index_incoming_webhooks_on_resultable"
  end

  create_table "interest_submissions", force: :cascade do |t|
    t.text "thing_interested_in"
    t.text "why_interested"
    t.text "current_solution"
    t.string "source_page"
    t.bigint "person_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["person_id"], name: "index_interest_submissions_on_person_id"
  end

  create_table "job_description_acknowledgements", force: :cascade do |t|
    t.bigint "company_teammate_id", null: false
    t.bigint "organization_id", null: false
    t.bigint "employment_tenure_id"
    t.bigint "position_id"
    t.string "typed_name", null: false
    t.datetime "signed_at", null: false
    t.text "document_html", null: false
    t.jsonb "snapshot", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "request_info", default: {}, null: false
    t.index ["company_teammate_id", "signed_at"], name: "idx_on_company_teammate_id_signed_at_67b9c148e9"
    t.index ["company_teammate_id"], name: "index_job_description_acknowledgements_on_company_teammate_id"
    t.index ["employment_tenure_id"], name: "index_job_description_acknowledgements_on_employment_tenure_id"
    t.index ["organization_id"], name: "index_job_description_acknowledgements_on_organization_id"
    t.index ["position_id"], name: "index_job_description_acknowledgements_on_position_id"
  end

  create_table "kudos_points_ledgers", force: :cascade do |t|
    t.bigint "company_teammate_id", null: false
    t.bigint "organization_id", null: false
    t.integer "points_to_give", default: 0, null: false
    t.integer "points_to_spend", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id", "organization_id"], name: "index_kudos_ledgers_on_teammate_and_organization", unique: true
    t.index ["organization_id"], name: "index_kudos_points_ledgers_on_organization_id"
  end

  create_table "kudos_redemptions", force: :cascade do |t|
    t.bigint "company_teammate_id", null: false
    t.bigint "organization_id", null: false
    t.bigint "kudos_reward_id", null: false
    t.integer "points_spent", null: false
    t.string "status", default: "pending", null: false
    t.datetime "fulfilled_at"
    t.string "external_reference"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id", "status"], name: "index_kudos_redemptions_on_company_teammate_id_and_status"
    t.index ["company_teammate_id"], name: "index_kudos_redemptions_on_company_teammate_id"
    t.index ["external_reference"], name: "index_kudos_redemptions_on_external_reference"
    t.index ["kudos_reward_id"], name: "index_kudos_redemptions_on_kudos_reward_id"
    t.index ["organization_id", "status"], name: "index_kudos_redemptions_on_organization_id_and_status"
    t.index ["organization_id"], name: "index_kudos_redemptions_on_organization_id"
    t.index ["status"], name: "index_kudos_redemptions_on_status"
  end

  create_table "kudos_rewards", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "cost_in_points", null: false
    t.string "reward_type", default: "gift_card", null: false
    t.boolean "active", default: true, null: false
    t.string "image_url"
    t.jsonb "metadata", default: {}
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_kudos_rewards_on_deleted_at"
    t.index ["organization_id", "active"], name: "index_kudos_rewards_on_organization_id_and_active"
    t.index ["organization_id"], name: "index_kudos_rewards_on_organization_id"
    t.index ["reward_type"], name: "index_kudos_rewards_on_reward_type"
  end

  create_table "kudos_transactions", force: :cascade do |t|
    t.string "type", null: false
    t.bigint "company_teammate_id", null: false
    t.bigint "organization_id", null: false
    t.integer "points_to_give_delta", default: 0
    t.integer "points_to_spend_delta", default: 0
    t.bigint "observation_id"
    t.bigint "triggering_transaction_id"
    t.bigint "company_teammate_banker_id"
    t.text "reason"
    t.bigint "kudos_redemption_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "observable_moment_id"
    t.index ["company_teammate_banker_id"], name: "index_kudos_transactions_on_company_teammate_banker_id"
    t.index ["company_teammate_id", "created_at"], name: "index_kudos_transactions_on_teammate_and_date"
    t.index ["company_teammate_id"], name: "index_kudos_transactions_on_company_teammate_id"
    t.index ["kudos_redemption_id"], name: "index_kudos_transactions_on_kudos_redemption_id"
    t.index ["observable_moment_id"], name: "index_kudos_transactions_on_observable_moment_id"
    t.index ["observation_id"], name: "index_kudos_transactions_on_observation_id"
    t.index ["organization_id"], name: "index_kudos_transactions_on_organization_id"
    t.index ["triggering_transaction_id"], name: "index_kudos_transactions_on_triggering_transaction_id"
    t.index ["type"], name: "index_kudos_transactions_on_type"
  end

  create_table "llm_invocations", force: :cascade do |t|
    t.string "purpose", null: false
    t.string "model_id", null: false
    t.string "status", default: "pending", null: false
    t.text "error_message"
    t.string "prompt_version"
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.integer "cached_tokens"
    t.integer "cache_creation_tokens"
    t.bigint "cost_micros"
    t.bigint "organization_id"
    t.bigint "triggered_by_teammate_id"
    t.string "parent_type"
    t.bigint "parent_id"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.integer "duration_ms"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "effort"
    t.integer "thinking_tokens"
    t.string "outcome"
    t.string "usage_outcome"
    t.integer "accuracy_promoted_count", default: 0, null: false
    t.integer "accuracy_dismissed_count", default: 0, null: false
    t.datetime "outcome_recorded_at"
    t.index ["organization_id"], name: "index_llm_invocations_on_organization_id"
    t.index ["parent_type", "parent_id"], name: "index_llm_invocations_on_parent_type_and_parent_id"
    t.index ["purpose", "status", "finished_at"], name: "index_llm_invocations_on_purpose_and_status_and_finished_at"
    t.index ["purpose"], name: "index_llm_invocations_on_purpose"
    t.index ["triggered_by_teammate_id"], name: "index_llm_invocations_on_triggered_by_teammate_id"
  end

  create_table "maap_proposal_links", force: :cascade do |t|
    t.bigint "parent_proposal_id", null: false
    t.bigint "child_proposal_id", null: false
    t.string "role", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["child_proposal_id"], name: "index_maap_proposal_links_on_child_proposal_id"
    t.index ["parent_proposal_id", "child_proposal_id", "role"], name: "index_maap_proposal_links_on_parent_child_role", unique: true
    t.index ["parent_proposal_id"], name: "index_maap_proposal_links_on_parent_proposal_id"
    t.index ["role"], name: "index_maap_proposal_links_on_role"
  end

  create_table "maap_proposals", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "proposable_type"
    t.bigint "proposable_id"
    t.string "kind", default: "edit", null: false
    t.string "status", default: "draft", null: false
    t.bigint "proposer_id", null: false
    t.bigint "decided_by_id"
    t.datetime "submitted_at"
    t.datetime "decided_at"
    t.text "decision_note"
    t.string "based_on_semantic_version"
    t.string "source", default: "in_product", null: false
    t.jsonb "proposed_payload", default: {}, null: false
    t.integer "content_schema_version", default: 1, null: false
    t.text "source_markdown"
    t.string "applied_version_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "baseline_payload"
    t.jsonb "decision_warnings", default: [], null: false
    t.string "create_key"
    t.index ["decided_by_id"], name: "index_maap_proposals_on_decided_by_id"
    t.index ["organization_id", "create_key"], name: "index_maap_proposals_on_organization_and_create_key", unique: true, where: "((create_key IS NOT NULL) AND ((status)::text = ANY (ARRAY[('draft'::character varying)::text, ('submitted'::character varying)::text])))"
    t.index ["organization_id", "kind", "status"], name: "index_maap_proposals_on_organization_kind_and_status"
    t.index ["organization_id", "status"], name: "index_maap_proposals_on_organization_and_status"
    t.index ["organization_id"], name: "index_maap_proposals_on_organization_id"
    t.index ["proposable_type", "proposable_id", "status"], name: "index_maap_proposals_on_proposable_and_status"
    t.index ["proposer_id", "status"], name: "index_maap_proposals_on_proposer_and_status"
    t.index ["proposer_id"], name: "index_maap_proposals_on_proposer_id"
  end

  create_table "maap_snapshots", force: :cascade do |t|
    t.bigint "employee_id"
    t.bigint "created_by_id"
    t.bigint "company_id"
    t.string "change_type", null: false
    t.text "reason", null: false
    t.jsonb "maap_data", default: {}
    t.jsonb "manager_request_info", default: {}, null: false
    t.date "effective_date"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "form_params"
    t.datetime "employee_acknowledged_at"
    t.jsonb "employee_acknowledgement_request_info", default: {}
    t.bigint "employee_company_teammate_id"
    t.bigint "creator_company_teammate_id"
    t.index ["change_type"], name: "index_maap_snapshots_on_change_type"
    t.index ["company_id"], name: "index_maap_snapshots_on_company_id"
    t.index ["created_by_id"], name: "index_maap_snapshots_on_created_by_id"
    t.index ["creator_company_teammate_id"], name: "index_maap_snapshots_on_creator_company_teammate_id"
    t.index ["effective_date"], name: "index_maap_snapshots_on_effective_date"
    t.index ["employee_acknowledged_at"], name: "index_maap_snapshots_on_employee_acknowledged_at"
    t.index ["employee_company_teammate_id"], name: "index_maap_snapshots_on_employee_company_teammate_id"
    t.index ["employee_id"], name: "index_maap_snapshots_on_employee_id"
    t.index ["maap_data"], name: "index_maap_snapshots_on_maap_data", using: :gin
    t.index ["manager_request_info"], name: "index_maap_snapshots_on_manager_request_info", using: :gin
  end

  create_table "mcp_access_tokens", force: :cascade do |t|
    t.bigint "person_id", null: false
    t.bigint "company_teammate_id", null: false
    t.string "token_digest", null: false
    t.string "name", default: "Claude Desktop", null: false
    t.datetime "last_used_at"
    t.datetime "revoked_at"
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id"], name: "index_mcp_access_tokens_on_company_teammate_id"
    t.index ["person_id"], name: "index_mcp_access_tokens_on_person_id"
    t.index ["revoked_at"], name: "index_mcp_access_tokens_on_revoked_at"
    t.index ["token_digest"], name: "index_mcp_access_tokens_on_token_digest", unique: true
  end

  create_table "mcp_oauth_access_tokens", force: :cascade do |t|
    t.string "token_digest", null: false
    t.bigint "mcp_oauth_client_id", null: false
    t.bigint "person_id", null: false
    t.bigint "company_teammate_id", null: false
    t.string "scope", default: "mcp", null: false
    t.string "resource"
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id"], name: "index_mcp_oauth_access_tokens_on_company_teammate_id"
    t.index ["mcp_oauth_client_id"], name: "index_mcp_oauth_access_tokens_on_mcp_oauth_client_id"
    t.index ["person_id"], name: "index_mcp_oauth_access_tokens_on_person_id"
    t.index ["token_digest"], name: "index_mcp_oauth_access_tokens_on_token_digest", unique: true
  end

  create_table "mcp_oauth_authorization_codes", force: :cascade do |t|
    t.string "code_digest", null: false
    t.bigint "mcp_oauth_client_id", null: false
    t.bigint "person_id", null: false
    t.bigint "company_teammate_id", null: false
    t.string "redirect_uri", null: false
    t.string "code_challenge", null: false
    t.string "code_challenge_method", default: "S256", null: false
    t.string "scope", default: "mcp", null: false
    t.string "resource"
    t.datetime "expires_at", null: false
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code_digest"], name: "index_mcp_oauth_authorization_codes_on_code_digest", unique: true
    t.index ["company_teammate_id"], name: "index_mcp_oauth_authorization_codes_on_company_teammate_id"
    t.index ["mcp_oauth_client_id"], name: "index_mcp_oauth_authorization_codes_on_mcp_oauth_client_id"
    t.index ["person_id"], name: "index_mcp_oauth_authorization_codes_on_person_id"
  end

  create_table "mcp_oauth_clients", force: :cascade do |t|
    t.string "client_id", null: false
    t.string "client_name"
    t.jsonb "redirect_uris", default: [], null: false
    t.string "token_endpoint_auth_method", default: "none", null: false
    t.jsonb "grant_types", default: [], null: false
    t.jsonb "response_types", default: [], null: false
    t.string "client_uri"
    t.string "logo_uri"
    t.string "registration_source", default: "dcr", null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_mcp_oauth_clients_on_client_id", unique: true
  end

  create_table "mcp_oauth_refresh_tokens", force: :cascade do |t|
    t.string "token_digest", null: false
    t.bigint "mcp_oauth_client_id", null: false
    t.bigint "person_id", null: false
    t.bigint "company_teammate_id", null: false
    t.string "scope", default: "mcp offline_access", null: false
    t.string "resource"
    t.datetime "expires_at"
    t.datetime "revoked_at"
    t.datetime "rotated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id"], name: "index_mcp_oauth_refresh_tokens_on_company_teammate_id"
    t.index ["mcp_oauth_client_id"], name: "index_mcp_oauth_refresh_tokens_on_mcp_oauth_client_id"
    t.index ["person_id"], name: "index_mcp_oauth_refresh_tokens_on_person_id"
    t.index ["token_digest"], name: "index_mcp_oauth_refresh_tokens_on_token_digest", unique: true
  end

  create_table "milestone_award_cosign_invites", force: :cascade do |t|
    t.bigint "milestone_award_id", null: false
    t.bigint "invitee_teammate_id", null: false
    t.datetime "declined_at"
    t.text "decline_reason"
    t.datetime "converted_to_feedback_at"
    t.bigint "feedback_request_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feedback_request_id"], name: "index_milestone_award_cosign_invites_on_feedback_request_id"
    t.index ["invitee_teammate_id"], name: "index_milestone_award_cosign_invites_on_invitee_teammate_id"
    t.index ["milestone_award_id", "invitee_teammate_id"], name: "index_milestone_award_cosign_invites_uniqueness", unique: true
    t.index ["milestone_award_id"], name: "index_milestone_award_cosign_invites_on_milestone_award_id"
  end

  create_table "milestone_awards", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.bigint "ability_id", null: false
    t.integer "official_milestone_level", null: false
    t.string "source", null: false
    t.bigint "certifying_teammate_id", null: false
    t.bigint "organization_id", null: false
    t.bigint "ability_milestone_calibration_item_id"
    t.text "certification_note"
    t.string "privacy_level", default: "company", null: false
    t.string "awarder_typed_name", null: false
    t.datetime "awarder_signed_at", null: false
    t.datetime "cosign_requested_at"
    t.datetime "awarder_skipped_cosign_at"
    t.bigint "cosigning_teammate_id"
    t.string "cosigner_typed_name"
    t.text "cosigner_reason"
    t.datetime "cosigner_signed_at"
    t.datetime "moderator_requires_cosign_at"
    t.bigint "moderator_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ability_id"], name: "index_milestone_awards_on_ability_id"
    t.index ["ability_milestone_calibration_item_id"], name: "idx_on_ability_milestone_calibration_item_id_55521b6379"
    t.index ["awarder_skipped_cosign_at"], name: "index_milestone_awards_on_awarder_skipped_cosign_at"
    t.index ["certifying_teammate_id"], name: "index_milestone_awards_on_certifying_teammate_id"
    t.index ["cosign_requested_at"], name: "index_milestone_awards_on_cosign_requested_at"
    t.index ["cosigning_teammate_id"], name: "index_milestone_awards_on_cosigning_teammate_id"
    t.index ["moderator_requires_cosign_at"], name: "index_milestone_awards_on_moderator_requires_cosign_at"
    t.index ["moderator_teammate_id"], name: "index_milestone_awards_on_moderator_teammate_id"
    t.index ["organization_id"], name: "index_milestone_awards_on_organization_id"
    t.index ["source"], name: "index_milestone_awards_on_source"
    t.index ["teammate_id"], name: "index_milestone_awards_on_teammate_id"
  end

  create_table "missing_resource_requests", force: :cascade do |t|
    t.bigint "missing_resource_id", null: false
    t.bigint "person_id"
    t.string "ip_address", null: false
    t.integer "request_count", default: 1, null: false
    t.text "user_agent"
    t.text "referrer"
    t.string "request_method"
    t.text "query_string"
    t.datetime "first_seen_at"
    t.datetime "last_seen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ip_address"], name: "index_missing_resource_requests_on_ip_address"
    t.index ["last_seen_at"], name: "index_missing_resource_requests_on_last_seen_at"
    t.index ["missing_resource_id", "person_id", "ip_address"], name: "index_missing_resource_requests_unique", unique: true
    t.index ["missing_resource_id"], name: "index_missing_resource_requests_on_missing_resource_id"
    t.index ["person_id"], name: "index_missing_resource_requests_on_person_id"
  end

  create_table "missing_resources", force: :cascade do |t|
    t.string "path", null: false
    t.integer "request_count", default: 0, null: false
    t.datetime "first_seen_at"
    t.datetime "last_seen_at"
    t.string "suggested_redirect_path"
    t.integer "suggestion_confidence"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["last_seen_at"], name: "index_missing_resources_on_last_seen_at"
    t.index ["path"], name: "index_missing_resources_on_path", unique: true
    t.index ["request_count"], name: "index_missing_resources_on_request_count"
  end

  create_table "notifications", force: :cascade do |t|
    t.string "notifiable_type", null: false
    t.bigint "notifiable_id", null: false
    t.bigint "main_thread_id"
    t.bigint "original_message_id"
    t.string "notification_type"
    t.string "message_id"
    t.string "status"
    t.jsonb "metadata"
    t.jsonb "rich_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "fallback_text"
    t.index ["main_thread_id"], name: "index_notifications_on_main_thread_id"
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable"
    t.index ["original_message_id"], name: "index_notifications_on_original_message_id"
  end

  create_table "object_maintainers", force: :cascade do |t|
    t.string "maintainable_type", null: false
    t.bigint "maintainable_id", null: false
    t.bigint "added_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "maintainer_type", null: false
    t.bigint "maintainer_id", null: false
    t.index ["added_by_id"], name: "index_object_maintainers_on_added_by_id"
    t.index ["maintainable_type", "maintainable_id"], name: "index_object_maintainers_on_maintainable"
    t.index ["maintainable_type", "maintainable_id"], name: "index_object_maintainers_unique_maintainable", unique: true
    t.index ["maintainer_type", "maintainer_id"], name: "index_object_maintainers_on_maintainer"
  end

  create_table "observable_moments", force: :cascade do |t|
    t.string "momentable_type", null: false
    t.bigint "momentable_id", null: false
    t.string "moment_type", null: false
    t.bigint "company_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "primary_potential_observer_id", null: false
    t.bigint "processed_by_teammate_id"
    t.datetime "occurred_at", null: false
    t.datetime "processed_at"
    t.jsonb "metadata", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id"], name: "index_observable_moments_on_company_id"
    t.index ["created_by_id"], name: "index_observable_moments_on_created_by_id"
    t.index ["metadata"], name: "index_observable_moments_on_metadata", using: :gin
    t.index ["moment_type"], name: "index_observable_moments_on_moment_type"
    t.index ["momentable_type", "momentable_id"], name: "index_observable_moments_on_momentable_type_and_momentable_id"
    t.index ["occurred_at"], name: "index_observable_moments_on_occurred_at"
    t.index ["primary_potential_observer_id", "processed_at"], name: "index_observable_moments_on_observer_and_processed"
    t.index ["primary_potential_observer_id"], name: "index_observable_moments_on_primary_potential_observer_id"
    t.index ["processed_at"], name: "index_observable_moments_on_processed_at"
  end

  create_table "observation_health_caches", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.bigint "organization_id", null: false
    t.datetime "refreshed_at"
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id"], name: "index_observation_health_caches_on_organization_id"
    t.index ["teammate_id", "organization_id"], name: "index_observation_health_caches_on_teammate_and_organization", unique: true
    t.index ["teammate_id"], name: "index_observation_health_caches_on_teammate_id"
  end

  create_table "observation_ratings", force: :cascade do |t|
    t.bigint "observation_id", null: false
    t.string "rateable_type", null: false
    t.bigint "rateable_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "rating", default: "na", null: false
    t.index ["observation_id", "rateable_type", "rateable_id"], name: "index_observation_ratings_unique", unique: true
    t.index ["observation_id"], name: "index_observation_ratings_on_observation_id"
    t.index ["rateable_type", "rateable_id"], name: "index_observation_ratings_on_rateable"
    t.index ["rateable_type", "rateable_id"], name: "index_observation_ratings_on_rateable_type_and_rateable_id"
  end

  create_table "observation_triggers", force: :cascade do |t|
    t.string "trigger_source", null: false
    t.string "trigger_type", null: false
    t.jsonb "trigger_data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["trigger_data"], name: "index_observation_triggers_on_trigger_data", using: :gin
    t.index ["trigger_source", "trigger_type"], name: "index_observation_triggers_on_trigger_source_and_trigger_type"
  end

  create_table "observations", force: :cascade do |t|
    t.bigint "observer_id", null: false
    t.bigint "company_id", null: false
    t.text "story"
    t.string "primary_feeling"
    t.string "secondary_feeling"
    t.datetime "observed_at"
    t.string "custom_slug"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "privacy_level", default: "observer_only", null: false
    t.datetime "published_at"
    t.jsonb "story_extras", default: {}
    t.string "observation_type", default: "generic", null: false
    t.string "created_as_type"
    t.bigint "observation_trigger_id"
    t.bigint "observable_moment_id"
    t.bigint "feedback_request_question_id"
    t.bigint "goal_id"
    t.datetime "gsd_notification_skipped_at"
    t.bigint "creator_company_teammate_id"
    t.index ["company_id", "goal_id"], name: "index_observations_on_company_id_and_goal_id"
    t.index ["company_id"], name: "index_observations_on_company_id"
    t.index ["created_as_type"], name: "index_observations_on_created_as_type"
    t.index ["creator_company_teammate_id"], name: "index_observations_on_creator_company_teammate_id"
    t.index ["custom_slug"], name: "index_observations_on_custom_slug", unique: true
    t.index ["deleted_at"], name: "index_observations_on_deleted_at"
    t.index ["feedback_request_question_id"], name: "index_observations_on_feedback_request_question_id"
    t.index ["goal_id"], name: "index_observations_on_goal_id"
    t.index ["observable_moment_id"], name: "index_observations_on_observable_moment_id"
    t.index ["observation_trigger_id"], name: "index_observations_on_observation_trigger_id"
    t.index ["observation_type"], name: "index_observations_on_observation_type"
    t.index ["observed_at", "id"], name: "index_observations_on_observed_at_and_id"
    t.index ["observed_at"], name: "index_observations_on_observed_at"
    t.index ["observer_id"], name: "index_observations_on_observer_id"
    t.index ["published_at"], name: "index_observations_on_published_at"
    t.index ["story_extras"], name: "index_observations_on_story_extras", using: :gin
  end

  create_table "observees", force: :cascade do |t|
    t.bigint "observation_id", null: false
    t.bigint "teammate_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["observation_id", "teammate_id"], name: "index_observees_on_observation_id_and_teammate_id", unique: true
    t.index ["observation_id"], name: "index_observees_on_observation_id"
    t.index ["teammate_id"], name: "index_observees_on_teammate_id"
  end

  create_table "og_consultations", force: :cascade do |t|
    t.string "kind", null: false
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.bigint "organization_id", null: false
    t.bigint "triggered_by_teammate_id"
    t.string "status", default: "pending", null: false
    t.boolean "billable", default: true, null: false
    t.string "prompt_version"
    t.string "model_id"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.text "error_message"
    t.integer "units_total", default: 1, null: false
    t.integer "units_completed", default: 0, null: false
    t.string "result_type"
    t.bigint "result_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["kind", "status", "completed_at"], name: "index_og_consultations_on_kind_and_status_and_completed_at"
    t.index ["organization_id", "status", "completed_at"], name: "idx_on_organization_id_status_completed_at_e186d49773"
    t.index ["result_type", "result_id"], name: "index_og_consultations_on_result_type_and_result_id"
    t.index ["subject_type", "subject_id", "kind"], name: "index_og_consultations_on_subject_type_and_subject_id_and_kind"
    t.index ["triggered_by_teammate_id"], name: "index_og_consultations_on_triggered_by_teammate_id"
  end

  create_table "og_scorecard_metric_thresholds", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "metric_key"
    t.string "threshold_mode"
    t.decimal "yellow_threshold"
    t.decimal "green_threshold"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "metric_key"], name: "idx_og_scorecard_thresholds_company_metric", unique: true
    t.index ["company_id"], name: "index_og_scorecard_metric_thresholds_on_company_id"
  end

  create_table "ogo_quality_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.text "output_text"
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "index_ogo_quality_results_on_og_consultation_id", unique: true
  end

  create_table "ogo_search_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.integer "items_count", default: 0, null: false
    t.integer "extraction_version"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "index_ogo_search_results_on_og_consultation_id", unique: true
  end

  create_table "one_on_one_links", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.string "url"
    t.jsonb "deep_integration_config", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["teammate_id"], name: "index_one_on_one_links_on_teammate_id"
  end

  create_table "organization_billing_settings", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "cadence", default: "monthly", null: false
    t.decimal "locked_pepm", precision: 10, scale: 2
    t.date "current_period_starts_on"
    t.date "next_payment_due_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id"], name: "index_organization_billing_settings_on_organization_id", unique: true
  end

  create_table "organizations", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at"
    t.jsonb "kudos_points_economy_config", default: {}
    t.bigint "observable_moment_notifier_teammate_id"
    t.bigint "minor_1_position_eligibility_requirement_id"
    t.bigint "minor_2_position_eligibility_requirement_id"
    t.bigint "minor_3_position_eligibility_requirement_id"
    t.text "job_description_disclaimer", default: "This job description is not designed to cover or contain a comprehensive list of duties or responsibilities. Duties may change or new ones may be assigned at any time.", null: false
    t.text "work_environment", default: "Prolonged periods of sitting at a desk and working on a computer.", null: false
    t.text "physical_requirements", default: "While performing the duties of this job, the employee may be regularly required to stand, sit, talk, hear, and use hands and fingers to operate a computer and keyboard. Specific vision abilities required by this job include close vision requirements due to computer work.", null: false
    t.text "travel", default: "Travel is on a voluntary basis.", null: false
    t.index ["deleted_at"], name: "index_organizations_on_deleted_at"
    t.index ["kudos_points_economy_config"], name: "index_organizations_on_kudos_points_economy_config", using: :gin
    t.index ["minor_1_position_eligibility_requirement_id"], name: "idx_on_minor_1_position_eligibility_requirement_id_86bf397477"
    t.index ["minor_2_position_eligibility_requirement_id"], name: "idx_on_minor_2_position_eligibility_requirement_id_bed31dbd53"
    t.index ["minor_3_position_eligibility_requirement_id"], name: "idx_on_minor_3_position_eligibility_requirement_id_ca91f18c27"
    t.index ["observable_moment_notifier_teammate_id"], name: "index_organizations_on_observable_moment_notifier_teammate_id"
  end

  create_table "page_visits", force: :cascade do |t|
    t.bigint "person_id", null: false
    t.text "url"
    t.string "page_title"
    t.text "user_agent"
    t.datetime "visited_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "visit_count", default: 1, null: false
    t.date "quarter_start", null: false
    t.index ["person_id", "url", "quarter_start"], name: "index_page_visits_on_person_url_quarter", unique: true
    t.index ["person_id"], name: "index_page_visits_on_person_id"
    t.index ["quarter_start"], name: "index_page_visits_on_quarter_start"
    t.index ["visited_at"], name: "index_page_visits_on_visited_at"
  end

  create_table "people", force: :cascade do |t|
    t.string "first_name"
    t.string "middle_name"
    t.string "last_name"
    t.string "suffix"
    t.string "unique_textable_phone_number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email"
    t.string "timezone"
    t.boolean "og_admin", default: false, null: false
    t.string "preferred_name"
    t.string "gender_identity"
    t.string "pronouns"
    t.string "slack_user_id"
    t.datetime "born_at"
    t.datetime "phone_verified_at"
    t.string "default_certificate_style"
    t.index ["og_admin"], name: "index_people_on_og_admin"
    t.index ["unique_textable_phone_number"], name: "index_people_on_unique_textable_phone_number", unique: true
  end

  create_table "person_identities", force: :cascade do |t|
    t.bigint "person_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.string "email", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name"
    t.string "profile_image_url"
    t.jsonb "raw_data"
    t.index ["email"], name: "index_person_identities_on_email"
    t.index ["person_id", "provider"], name: "index_person_identities_on_person_id_and_provider"
    t.index ["person_id"], name: "index_person_identities_on_person_id"
    t.index ["provider", "uid"], name: "index_person_identities_on_provider_and_uid", unique: true
  end

  create_table "pg_search_documents", force: :cascade do |t|
    t.text "content"
    t.string "searchable_type"
    t.bigint "searchable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["searchable_type", "searchable_id"], name: "index_pg_search_documents_on_searchable"
  end

  create_table "position_abilities", force: :cascade do |t|
    t.bigint "position_id", null: false
    t.bigint "ability_id", null: false
    t.integer "milestone_level", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ability_id"], name: "index_position_abilities_on_ability_id"
    t.index ["milestone_level"], name: "index_position_abilities_on_milestone_level"
    t.index ["position_id", "ability_id"], name: "index_position_abilities_on_position_and_ability_unique", unique: true
    t.index ["position_id"], name: "index_position_abilities_on_position_id"
  end

  create_table "position_assignments", force: :cascade do |t|
    t.bigint "position_id", null: false
    t.bigint "assignment_id", null: false
    t.string "assignment_type", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "min_estimated_energy"
    t.integer "max_estimated_energy"
    t.index ["assignment_id"], name: "index_position_assignments_on_assignment_id"
    t.index ["assignment_type"], name: "index_position_assignments_on_assignment_type"
    t.index ["position_id", "assignment_id"], name: "index_position_assignments_on_position_and_assignment_unique", unique: true
    t.index ["position_id"], name: "index_position_assignments_on_position_id"
  end

  create_table "position_change_eligibility_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.bigint "position_id", null: false
    t.text "output_text"
    t.text "manager_only_output_text"
    t.text "teammate_only_output_text"
    t.boolean "manager_only_ran", default: false, null: false
    t.boolean "teammate_only_ran", default: false, null: false
    t.string "change_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "idx_on_og_consultation_id_daec45875a", unique: true
    t.index ["position_id"], name: "index_position_change_eligibility_results_on_position_id"
  end

  create_table "position_check_ins", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.bigint "employment_tenure_id", null: false
    t.date "check_in_started_on", null: false
    t.integer "employee_rating"
    t.text "employee_private_notes"
    t.datetime "employee_completed_at"
    t.integer "manager_rating"
    t.text "manager_private_notes"
    t.datetime "manager_completed_at"
    t.bigint "manager_completed_by_id"
    t.integer "official_rating"
    t.text "shared_notes"
    t.datetime "official_check_in_completed_at"
    t.bigint "finalized_by_id"
    t.bigint "maap_snapshot_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "manager_completed_by_teammate_id"
    t.bigint "finalized_by_teammate_id"
    t.datetime "employee_acknowledged_at"
    t.text "employee_acknowledgement_notes"
    t.jsonb "employee_acknowledgement_request_info", default: {}, null: false
    t.index ["employee_acknowledged_at"], name: "index_position_check_ins_on_employee_acknowledged_at"
    t.index ["employee_completed_at"], name: "index_position_check_ins_on_employee_completed_at"
    t.index ["employment_tenure_id"], name: "index_position_check_ins_on_employment_tenure_id"
    t.index ["finalized_by_id"], name: "index_position_check_ins_on_finalized_by_id"
    t.index ["finalized_by_teammate_id"], name: "index_position_check_ins_on_finalized_by_teammate_id"
    t.index ["maap_snapshot_id"], name: "index_position_check_ins_on_maap_snapshot_id"
    t.index ["manager_completed_at"], name: "index_position_check_ins_on_manager_completed_at"
    t.index ["manager_completed_by_id"], name: "index_position_check_ins_on_manager_completed_by_id"
    t.index ["manager_completed_by_teammate_id"], name: "index_position_check_ins_on_manager_completed_by_teammate_id"
    t.index ["official_check_in_completed_at"], name: "index_position_check_ins_on_official_check_in_completed_at"
    t.index ["teammate_id", "check_in_started_on"], name: "idx_on_teammate_id_check_in_started_on_52d3f0832c"
    t.index ["teammate_id", "employee_completed_at"], name: "index_position_check_ins_on_teammate_employee_completed_desc", order: { employee_completed_at: :desc }
    t.index ["teammate_id", "manager_completed_at"], name: "index_position_check_ins_on_teammate_manager_completed_desc", order: { manager_completed_at: :desc }
    t.index ["teammate_id", "official_check_in_completed_at"], name: "index_position_check_ins_on_teammate_official_completed_desc", order: { official_check_in_completed_at: :desc }
    t.index ["teammate_id"], name: "index_position_check_ins_on_teammate_id"
    t.check_constraint "employee_rating IS NULL OR employee_rating >= '-3'::integer AND employee_rating <= 3", name: "valid_employee_rating_range"
    t.check_constraint "manager_rating IS NULL OR manager_rating >= '-3'::integer AND manager_rating <= 3", name: "valid_manager_rating_range"
    t.check_constraint "official_rating IS NULL OR official_rating >= '-3'::integer AND official_rating <= 3", name: "valid_official_rating_range"
  end

  create_table "position_clarity_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.text "output_text"
    t.string "clarity_rating"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "index_position_clarity_results_on_og_consultation_id", unique: true
  end

  create_table "position_eligibility_requirements", force: :cascade do |t|
    t.string "requirements_fingerprint", null: false
    t.string "mileage_threshold_type"
    t.integer "mileage_threshold_value"
    t.integer "position_check_in_minimum_rating"
    t.integer "position_check_in_minimum_months"
    t.integer "required_assignment_minimum_months"
    t.decimal "required_assignment_pct_meeting", precision: 8, scale: 2
    t.decimal "required_assignment_pct_exceeding", precision: 8, scale: 2
    t.integer "unique_to_you_minimum_months"
    t.decimal "unique_to_you_pct_meeting", precision: 8, scale: 2
    t.decimal "unique_to_you_pct_exceeding", precision: 8, scale: 2
    t.integer "aspirational_minimum_months"
    t.decimal "aspirational_pct_meeting", precision: 8, scale: 2
    t.decimal "aspirational_pct_exceeding", precision: 8, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["requirements_fingerprint"], name: "idx_position_eligibility_req_fingerprint", unique: true
  end

  create_table "position_expectation_alignment_scores", force: :cascade do |t|
    t.bigint "position_id", null: false
    t.bigint "organization_id", null: false
    t.decimal "score", precision: 5, scale: 1
    t.jsonb "cells", default: [], null: false
    t.integer "required_assignments_count", default: 0, null: false
    t.datetime "calculated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["calculated_at"], name: "index_position_expectation_alignment_scores_on_calculated_at"
    t.index ["organization_id"], name: "index_position_expectation_alignment_scores_on_organization_id"
    t.index ["position_id"], name: "index_position_expectation_alignment_scores_on_position_id", unique: true
  end

  create_table "position_levels", force: :cascade do |t|
    t.bigint "position_major_level_id", null: false
    t.string "level", null: false
    t.text "ideal_assignment_goal_types"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["position_major_level_id", "level"], name: "index_position_levels_on_position_major_level_id_and_level", unique: true
    t.index ["position_major_level_id"], name: "index_position_levels_on_position_major_level_id"
  end

  create_table "position_major_levels", force: :cascade do |t|
    t.string "description"
    t.integer "major_level", null: false
    t.string "set_name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["set_name", "major_level"], name: "index_position_major_levels_on_set_name_and_major_level", unique: true
  end

  create_table "position_suggestion_assignment_links", force: :cascade do |t|
    t.bigint "position_suggestion_id", null: false
    t.bigint "assignment_id", null: false
    t.string "action", null: false
    t.string "assignment_type", null: false
    t.integer "min_estimated_energy"
    t.integer "max_estimated_energy"
    t.bigint "last_modified_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignment_id"], name: "index_position_suggestion_assignment_links_on_assignment_id"
    t.index ["last_modified_by_id"], name: "idx_on_last_modified_by_id_eebc40000e"
    t.index ["position_suggestion_id", "assignment_id"], name: "index_position_suggestion_assignment_links_unique", unique: true
    t.index ["position_suggestion_id"], name: "idx_on_position_suggestion_id_27436febc5"
  end

  create_table "position_suggestion_assignment_outcomes", force: :cascade do |t|
    t.bigint "position_suggestion_assignment_id", null: false
    t.text "description", null: false
    t.string "outcome_type", null: false
    t.string "progress_report_url"
    t.string "management_relationship_filter"
    t.string "team_relationship_filter"
    t.string "consumer_assignment_filter"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["position_suggestion_assignment_id"], name: "index_ps_assignment_outcomes_on_draft_id"
  end

  create_table "position_suggestion_assignments", force: :cascade do |t|
    t.bigint "position_suggestion_id", null: false
    t.bigint "source_assignment_id", null: false
    t.string "title", null: false
    t.text "tagline"
    t.text "required_activities"
    t.text "handbook"
    t.bigint "last_modified_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["last_modified_by_id"], name: "index_position_suggestion_assignments_on_last_modified_by_id"
    t.index ["position_suggestion_id", "source_assignment_id"], name: "index_position_suggestion_assignments_unique", unique: true
    t.index ["position_suggestion_id"], name: "idx_on_position_suggestion_id_fa149a4687"
    t.index ["source_assignment_id"], name: "index_position_suggestion_assignments_on_source_assignment_id"
  end

  create_table "position_suggestion_milestones", force: :cascade do |t|
    t.bigint "position_suggestion_id", null: false
    t.string "milestoneable_type", null: false
    t.bigint "milestoneable_id", null: false
    t.integer "suggested_milestone_level", null: false
    t.bigint "last_modified_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "decision"
    t.bigint "processed_by_id"
    t.datetime "processed_at"
    t.index ["last_modified_by_id"], name: "index_position_suggestion_milestones_on_last_modified_by_id"
    t.index ["milestoneable_type", "milestoneable_id"], name: "index_position_suggestion_milestones_on_milestoneable"
    t.index ["position_suggestion_id", "milestoneable_type", "milestoneable_id"], name: "index_position_suggestion_milestones_unique", unique: true
    t.index ["position_suggestion_id"], name: "index_position_suggestion_milestones_on_position_suggestion_id"
    t.index ["processed_by_id"], name: "index_position_suggestion_milestones_on_processed_by_id"
  end

  create_table "position_suggestion_participants", force: :cascade do |t|
    t.bigint "position_suggestion_id", null: false
    t.bigint "company_teammate_id", null: false
    t.string "participation_status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id"], name: "index_position_suggestion_participants_on_company_teammate_id"
    t.index ["position_suggestion_id", "company_teammate_id"], name: "index_position_suggestion_participants_unique", unique: true
    t.index ["position_suggestion_id"], name: "idx_on_position_suggestion_id_17f889e33c"
  end

  create_table "position_suggestions", force: :cascade do |t|
    t.bigint "position_id", null: false
    t.bigint "organization_id", null: false
    t.string "status", default: "open", null: false
    t.bigint "opened_by_id", null: false
    t.bigint "closed_by_id"
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["closed_by_id"], name: "index_position_suggestions_on_closed_by_id"
    t.index ["opened_by_id"], name: "index_position_suggestions_on_opened_by_id"
    t.index ["organization_id"], name: "index_position_suggestions_on_organization_id"
    t.index ["position_id", "status"], name: "index_position_suggestions_one_open_per_position", unique: true, where: "((status)::text = 'open'::text)"
    t.index ["position_id"], name: "index_position_suggestions_on_position_id"
    t.index ["status"], name: "index_position_suggestions_on_status"
  end

  create_table "positions", force: :cascade do |t|
    t.bigint "title_id", null: false
    t.bigint "position_level_id", null: false
    t.text "position_summary"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "semantic_version", default: "0.0.1", null: false
    t.datetime "deleted_at"
    t.bigint "position_eligibility_requirement_id"
    t.text "assignments_audit_snapshot"
    t.index ["deleted_at"], name: "index_positions_on_deleted_at"
    t.index ["position_eligibility_requirement_id"], name: "index_positions_on_position_eligibility_requirement_id"
    t.index ["position_level_id"], name: "index_positions_on_position_level_id"
    t.index ["title_id", "position_level_id"], name: "index_positions_on_type_and_level_unique", unique: true
    t.index ["title_id"], name: "index_positions_on_title_id"
  end

  create_table "possible_observation_consults", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "creator_company_teammate_id", null: false
    t.string "display_name", null: false
    t.text "source_text"
    t.jsonb "suggested_teammate_ids", default: [], null: false
    t.jsonb "confirmed_teammate_ids", default: [], null: false
    t.string "people_status", default: "suggested", null: false
    t.string "extraction_status", default: "ready", null: false
    t.text "extraction_error"
    t.jsonb "extractions", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "source_metadata", default: {}, null: false
    t.boolean "prompt_debug", default: false, null: false
    t.jsonb "speaker_map", default: {}, null: false
    t.jsonb "cue_annotations", default: {}, null: false
    t.string "first_pass_status", default: "ready", null: false
    t.text "first_pass_error"
    t.jsonb "first_pass_snapshot", default: {}, null: false
    t.index ["creator_company_teammate_id"], name: "idx_on_creator_company_teammate_id_3cbc8c0c14"
    t.index ["extraction_status"], name: "index_possible_observation_consults_on_extraction_status"
    t.index ["first_pass_status"], name: "index_possible_observation_consults_on_first_pass_status"
    t.index ["organization_id"], name: "index_possible_observation_consults_on_organization_id"
    t.index ["people_status"], name: "index_possible_observation_consults_on_people_status"
    t.index ["prompt_debug"], name: "index_possible_observation_consults_on_prompt_debug"
  end

  create_table "possible_observation_slack_search_batches", force: :cascade do |t|
    t.bigint "possible_observation_slack_search_id", null: false
    t.integer "position", null: false
    t.jsonb "message_keys", default: [], null: false
    t.integer "messages_count", default: 0, null: false
    t.string "oldest_ts"
    t.string "newest_ts"
    t.jsonb "extractions", default: {}, null: false
    t.string "extraction_status", default: "ready", null: false
    t.text "extraction_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["extraction_status"], name: "idx_on_extraction_status_9b48cbf891"
    t.index ["possible_observation_slack_search_id", "position"], name: "idx_poss_obs_slack_search_batches_on_search_and_position", unique: true
    t.index ["possible_observation_slack_search_id"], name: "idx_poss_obs_slack_search_batches_on_search_id"
  end

  create_table "possible_observation_slack_searches", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "creator_company_teammate_id", null: false
    t.bigint "subject_company_teammate_id", null: false
    t.string "display_name", null: false
    t.integer "window_days", default: 90, null: false
    t.string "query", default: "", null: false
    t.jsonb "raw_results", default: {}, null: false
    t.string "search_status", default: "pending", null: false
    t.text "search_error"
    t.jsonb "extractions", default: {}, null: false
    t.string "extraction_status", default: "ready", null: false
    t.text "extraction_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "messages_count", default: 0, null: false
    t.integer "filtered_messages_count", default: 0, null: false
    t.boolean "auto_extract_after_search", default: false, null: false
    t.string "auto_extract_model_id"
    t.integer "memo_hit_count", default: 0, null: false
    t.integer "memo_miss_count", default: 0, null: false
    t.index ["creator_company_teammate_id"], name: "idx_on_creator_company_teammate_id_27e60c973a"
    t.index ["extraction_status"], name: "index_possible_observation_slack_searches_on_extraction_status"
    t.index ["organization_id"], name: "index_possible_observation_slack_searches_on_organization_id"
    t.index ["search_status"], name: "index_possible_observation_slack_searches_on_search_status"
    t.index ["subject_company_teammate_id", "created_at"], name: "index_poss_obs_slack_searches_on_subject_and_created"
    t.index ["subject_company_teammate_id"], name: "idx_on_subject_company_teammate_id_6d06dace93"
  end

  create_table "prompt_answers", force: :cascade do |t|
    t.bigint "prompt_id", null: false
    t.bigint "prompt_question_id", null: false
    t.text "text"
    t.bigint "updated_by_company_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["prompt_id", "prompt_question_id"], name: "index_prompt_answers_on_prompt_id_and_prompt_question_id", unique: true
    t.index ["prompt_id"], name: "index_prompt_answers_on_prompt_id"
    t.index ["prompt_question_id"], name: "index_prompt_answers_on_prompt_question_id"
    t.index ["updated_by_company_teammate_id"], name: "index_prompt_answers_on_updated_by_company_teammate_id"
  end

  create_table "prompt_goals", force: :cascade do |t|
    t.bigint "prompt_id", null: false
    t.bigint "goal_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["goal_id"], name: "index_prompt_goals_on_goal_id"
    t.index ["prompt_id", "goal_id"], name: "index_prompt_goals_on_prompt_id_and_goal_id", unique: true
    t.index ["prompt_id"], name: "index_prompt_goals_on_prompt_id"
  end

  create_table "prompt_questions", force: :cascade do |t|
    t.bigint "prompt_template_id", null: false
    t.string "label", null: false
    t.text "placeholder_text"
    t.text "helper_text"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "archived_at"
    t.index ["archived_at"], name: "index_prompt_questions_on_archived_at"
    t.index ["prompt_template_id", "position"], name: "index_prompt_questions_on_prompt_template_id_and_position", unique: true
    t.index ["prompt_template_id"], name: "index_prompt_questions_on_prompt_template_id"
  end

  create_table "prompt_templates", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "title", null: false
    t.text "description"
    t.date "available_at"
    t.boolean "is_primary", default: false, null: false
    t.boolean "is_secondary", default: false, null: false
    t.boolean "is_tertiary", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["available_at"], name: "index_prompt_templates_on_available_at"
    t.index ["company_id", "is_primary"], name: "index_prompt_templates_on_company_id_and_is_primary", where: "(is_primary = true)"
    t.index ["company_id", "is_secondary"], name: "index_prompt_templates_on_company_id_and_is_secondary", where: "(is_secondary = true)"
    t.index ["company_id", "is_tertiary"], name: "index_prompt_templates_on_company_id_and_is_tertiary", where: "(is_tertiary = true)"
    t.index ["company_id"], name: "index_prompt_templates_on_company_id"
  end

  create_table "prompts", force: :cascade do |t|
    t.bigint "company_teammate_id", null: false
    t.bigint "prompt_template_id", null: false
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id", "prompt_template_id"], name: "index_prompts_on_company_teammate_id_and_prompt_template_id"
    t.index ["company_teammate_id", "prompt_template_id"], name: "index_prompts_on_teammate_and_template_when_open", unique: true, where: "(closed_at IS NULL)"
    t.index ["company_teammate_id"], name: "index_prompts_on_company_teammate_id"
    t.index ["prompt_template_id"], name: "index_prompts_on_prompt_template_id"
  end

  create_table "protect_flow_nudge_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.text "output_text"
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "index_protect_flow_nudge_results_on_og_consultation_id", unique: true
  end

  create_table "required_assignment_known_for_nows", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.bigint "position_id", null: false
    t.bigint "assignment_id", null: false
    t.date "revisit_on", null: false
    t.bigint "acknowledged_by_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["acknowledged_by_teammate_id"], name: "idx_on_acknowledged_by_teammate_id_d9684e3c58"
    t.index ["assignment_id"], name: "index_required_assignment_known_for_nows_on_assignment_id"
    t.index ["position_id"], name: "index_required_assignment_known_for_nows_on_position_id"
    t.index ["teammate_id", "position_id", "assignment_id"], name: "index_required_assignment_known_for_nows_uniqueness", unique: true
    t.index ["teammate_id"], name: "index_required_assignment_known_for_nows_on_teammate_id"
  end

  create_table "search_query_logs", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "company_teammate_id", null: false
    t.string "query", null: false
    t.integer "results_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id", "created_at"], name: "index_search_query_logs_on_company_teammate_id_and_created_at"
    t.index ["company_teammate_id"], name: "index_search_query_logs_on_company_teammate_id"
    t.index ["organization_id", "created_at"], name: "index_search_query_logs_on_organization_id_and_created_at"
    t.index ["organization_id"], name: "index_search_query_logs_on_organization_id"
  end

  create_table "seat_titles", force: :cascade do |t|
    t.bigint "seat_id", null: false
    t.bigint "title_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["seat_id", "title_id"], name: "index_seat_titles_on_seat_id_and_title_id", unique: true
    t.index ["seat_id"], name: "index_seat_titles_on_seat_id"
    t.index ["title_id"], name: "index_seat_titles_on_title_id"
  end

  create_table "seats", force: :cascade do |t|
    t.bigint "title_id", null: false
    t.date "seat_needed_by", null: false
    t.string "job_classification", default: "Salaried Exempt"
    t.string "team"
    t.text "reports"
    t.text "measurable_outcomes"
    t.text "work_environment"
    t.text "physical_requirements"
    t.text "travel"
    t.text "why_needed"
    t.text "why_now"
    t.text "costs_risks"
    t.string "state", default: "draft", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "seat_disclaimer"
    t.bigint "reports_to_seat_id"
    t.bigint "team_id"
    t.string "job_posting_url"
    t.index ["reports_to_seat_id"], name: "index_seats_on_reports_to_seat_id"
    t.index ["team_id"], name: "index_seats_on_team_id"
    t.index ["title_id", "seat_needed_by"], name: "index_seats_on_position_type_and_needed_by", unique: true
    t.index ["title_id"], name: "index_seats_on_title_id"
  end

  create_table "slack_configurations", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "workspace_id", null: false
    t.string "workspace_name", null: false
    t.string "bot_token", null: false
    t.string "default_channel", default: "#bot-test"
    t.string "bot_username", default: "OG"
    t.string "bot_emoji", default: ":sparkles:"
    t.datetime "installed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "bot_user_id"
    t.string "workspace_url"
    t.string "workspace_subdomain"
    t.bigint "created_by_id"
    t.index ["bot_token"], name: "index_slack_configurations_on_bot_token", unique: true
    t.index ["created_by_id"], name: "index_slack_configurations_on_created_by_id"
    t.index ["organization_id"], name: "index_slack_configurations_on_organization_id"
    t.index ["workspace_id"], name: "index_slack_configurations_on_workspace_id", unique: true
  end

  create_table "slack_ogo_extraction_memos", force: :cascade do |t|
    t.bigint "subject_company_teammate_id", null: false
    t.string "context_fingerprint", limit: 64, null: false
    t.string "prompt_version", null: false
    t.string "model_id", null: false
    t.string "channel_id", null: false
    t.string "message_ts", null: false
    t.jsonb "raw_items", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["subject_company_teammate_id", "context_fingerprint", "prompt_version", "model_id", "channel_id", "message_ts"], name: "idx_slack_ogo_extraction_memos_uniq", unique: true
    t.index ["subject_company_teammate_id"], name: "idx_slack_ogo_extraction_memos_on_subject_id"
  end

  create_table "slack_pogo_auto_refresh_enrollments", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "runner_company_teammate_id", null: false
    t.bigint "subject_company_teammate_id", null: false
    t.string "source", default: "manual", null: false
    t.datetime "last_refreshed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["last_refreshed_at"], name: "index_slack_pogo_auto_refresh_enrollments_on_last_refreshed_at"
    t.index ["organization_id"], name: "index_slack_pogo_auto_refresh_enrollments_on_organization_id"
    t.index ["runner_company_teammate_id", "subject_company_teammate_id"], name: "idx_slack_pogo_auto_refresh_enrollments_uniq", unique: true
    t.index ["runner_company_teammate_id"], name: "idx_slack_pogo_auto_refresh_on_runner"
    t.index ["source"], name: "index_slack_pogo_auto_refresh_enrollments_on_source"
    t.index ["subject_company_teammate_id"], name: "idx_slack_pogo_auto_refresh_on_subject"
  end

  create_table "slack_possible_observations", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "subject_company_teammate_id", null: false
    t.string "channel_id", null: false
    t.string "message_ts", null: false
    t.string "visibility", default: "private_or_dm", null: false
    t.jsonb "discoverer_company_teammate_ids", default: [], null: false
    t.bigint "possible_observation_slack_search_id"
    t.bigint "possible_observation_slack_search_batch_id"
    t.string "extraction_item_id"
    t.jsonb "payload", default: {}, null: false
    t.datetime "dismissed_at"
    t.bigint "dismissed_by_company_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "discovery_search_ids", default: [], null: false
    t.index ["discovery_search_ids"], name: "index_slack_possible_observations_on_discovery_search_ids", using: :gin
    t.index ["dismissed_at"], name: "index_slack_possible_observations_on_dismissed_at"
    t.index ["organization_id"], name: "index_slack_possible_observations_on_organization_id"
    t.index ["subject_company_teammate_id", "channel_id", "message_ts"], name: "idx_slack_possible_observations_uniq", unique: true
    t.index ["subject_company_teammate_id"], name: "idx_slack_possible_observations_on_subject_id"
    t.index ["visibility"], name: "index_slack_possible_observations_on_visibility"
  end

  create_table "sms_ping_sessions", force: :cascade do |t|
    t.string "from_phone", null: false
    t.integer "target_count", null: false
    t.integer "next_ping", default: 1, null: false
    t.boolean "active", default: true, null: false
    t.datetime "last_pinged_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "interval_minutes", default: 60, null: false
    t.index ["active"], name: "index_sms_ping_sessions_on_active"
    t.index ["from_phone"], name: "index_sms_ping_sessions_on_from_phone", unique: true
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.binary "key", null: false
    t.binary "value", null: false
    t.datetime "created_at", null: false
    t.bigint "key_hash", null: false
    t.integer "byte_size", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "talent_density_stances", force: :cascade do |t|
    t.bigint "company_teammate_id", null: false
    t.bigint "company_id", null: false
    t.string "stance"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "stance_set_by_id"
    t.datetime "stance_set_at"
    t.date "period_month", null: false
    t.index ["company_id"], name: "index_talent_density_stances_on_company_id"
    t.index ["company_teammate_id", "period_month"], name: "index_talent_density_stances_on_teammate_and_period", unique: true
    t.index ["stance_set_by_id"], name: "index_talent_density_stances_on_stance_set_by_id"
  end

  create_table "team_asana_links", force: :cascade do |t|
    t.bigint "team_id", null: false
    t.string "url"
    t.jsonb "deep_integration_config", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["team_id"], name: "index_team_asana_links_on_team_id", unique: true
  end

  create_table "team_assignment_coverers", force: :cascade do |t|
    t.bigint "team_assignment_need_id", null: false
    t.bigint "company_teammate_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id"], name: "index_team_assignment_coverers_on_company_teammate_id"
    t.index ["team_assignment_need_id", "company_teammate_id"], name: "index_team_assignment_coverers_on_need_and_teammate", unique: true
    t.index ["team_assignment_need_id"], name: "index_team_assignment_coverers_on_team_assignment_need_id"
  end

  create_table "team_assignment_needs", force: :cascade do |t|
    t.bigint "team_id", null: false
    t.bigint "assignment_id", null: false
    t.string "need_type", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignment_id"], name: "index_team_assignment_needs_on_assignment_id"
    t.index ["need_type"], name: "index_team_assignment_needs_on_need_type"
    t.index ["team_id", "assignment_id"], name: "index_team_assignment_needs_on_team_id_and_assignment_id", unique: true
    t.index ["team_id"], name: "index_team_assignment_needs_on_team_id"
  end

  create_table "team_members", force: :cascade do |t|
    t.bigint "team_id", null: false
    t.bigint "company_teammate_id", null: false
    t.bigint "migrate_from_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_teammate_id"], name: "index_team_members_on_company_teammate_id"
    t.index ["migrate_from_teammate_id"], name: "index_team_members_on_migrate_from_teammate_id", unique: true
    t.index ["team_id", "company_teammate_id"], name: "index_team_members_on_team_id_and_company_teammate_id", unique: true
    t.index ["team_id"], name: "index_team_members_on_team_id"
  end

  create_table "team_primary_outcomes", force: :cascade do |t|
    t.bigint "team_id", null: false
    t.bigint "assignment_outcome_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignment_outcome_id"], name: "index_team_primary_outcomes_on_assignment_outcome_id"
    t.index ["team_id", "assignment_outcome_id"], name: "index_team_primary_outcomes_on_team_and_outcome", unique: true
    t.index ["team_id"], name: "index_team_primary_outcomes_on_team_id"
  end

  create_table "teammate_growth_results", force: :cascade do |t|
    t.bigint "og_consultation_id", null: false
    t.text "output_text"
    t.string "clarity_rating"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["og_consultation_id"], name: "index_teammate_growth_results_on_og_consultation_id", unique: true
  end

  create_table "teammate_identities", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.string "email"
    t.string "name"
    t.string "profile_image_url"
    t.jsonb "raw_data", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "uid"], name: "index_teammate_identities_on_provider_and_uid", unique: true
    t.index ["teammate_id", "provider"], name: "index_teammate_identities_on_teammate_and_provider"
    t.index ["teammate_id"], name: "index_teammate_identities_on_teammate_id"
  end

  create_table "teammate_milestones", force: :cascade do |t|
    t.bigint "ability_id", null: false
    t.integer "milestone_level", null: false
    t.date "attained_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "teammate_id"
    t.bigint "certifying_teammate_id", default: -1
    t.text "certification_note"
    t.datetime "published_at"
    t.bigint "published_by_teammate_id"
    t.datetime "public_profile_published_at"
    t.bigint "milestone_award_id"
    t.datetime "told_in_person_at"
    t.bigint "told_in_person_by_teammate_id"
    t.string "certificate_style"
    t.index ["ability_id"], name: "index_teammate_milestones_on_ability_id"
    t.index ["attained_at"], name: "index_teammate_milestones_on_attained_at"
    t.index ["certifying_teammate_id"], name: "index_teammate_milestones_on_certifying_teammate_id"
    t.index ["milestone_award_id"], name: "index_teammate_milestones_on_milestone_award_id"
    t.index ["milestone_level"], name: "index_teammate_milestones_on_milestone_level"
    t.index ["public_profile_published_at"], name: "index_teammate_milestones_on_public_profile_published_at"
    t.index ["published_at"], name: "index_teammate_milestones_on_published_at"
    t.index ["published_by_teammate_id"], name: "index_teammate_milestones_on_published_by_teammate_id"
    t.index ["teammate_id"], name: "index_teammate_milestones_on_teammate_id"
    t.index ["told_in_person_by_teammate_id"], name: "index_teammate_milestones_on_told_in_person_by_teammate_id"
  end

  create_table "teammate_name_aliases", force: :cascade do |t|
    t.bigint "teammate_id", null: false
    t.string "name", null: false
    t.string "normalized_name", null: false
    t.string "source", default: "manual", null: false
    t.bigint "created_by_company_teammate_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_company_teammate_id"], name: "index_teammate_name_aliases_on_created_by_company_teammate_id"
    t.index ["normalized_name"], name: "index_teammate_name_aliases_on_normalized_name"
    t.index ["teammate_id", "normalized_name"], name: "index_teammate_name_aliases_on_teammate_and_normalized_name", unique: true
    t.index ["teammate_id"], name: "index_teammate_name_aliases_on_teammate_id"
  end

  create_table "teammates", force: :cascade do |t|
    t.bigint "person_id", null: false
    t.bigint "organization_id", null: false
    t.boolean "can_manage_employment"
    t.boolean "can_manage_maap"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "can_create_employment"
    t.datetime "first_employed_at"
    t.datetime "last_terminated_at"
    t.boolean "can_manage_prompts"
    t.boolean "can_manage_departments_and_teams"
    t.boolean "can_customize_company", default: false
    t.boolean "can_manage_kudos_rewards", default: false, null: false
    t.bigint "next_goal_position_id"
    t.date "clarity_check_in_grace_until"
    t.boolean "slack_pogo_auto_refresh_hub_enabled", default: false, null: false
    t.boolean "can_manage_billing", default: false, null: false
    t.boolean "can_manage_clarity_library", default: false, null: false
    t.index ["can_customize_company"], name: "index_teammates_on_can_customize_company"
    t.index ["can_manage_billing"], name: "index_teammates_on_can_manage_billing"
    t.index ["can_manage_clarity_library"], name: "index_teammates_on_can_manage_clarity_library"
    t.index ["can_manage_departments_and_teams"], name: "index_teammates_on_can_manage_departments_and_teams"
    t.index ["can_manage_employment"], name: "index_teammates_on_can_manage_employment"
    t.index ["can_manage_kudos_rewards"], name: "index_teammates_on_can_manage_kudos_rewards"
    t.index ["can_manage_maap"], name: "index_teammates_on_can_manage_maap"
    t.index ["can_manage_prompts"], name: "index_teammates_on_can_manage_prompts"
    t.index ["first_employed_at", "last_terminated_at"], name: "index_teammates_on_first_employed_at_and_last_terminated_at"
    t.index ["first_employed_at"], name: "index_teammates_on_first_employed_at"
    t.index ["last_terminated_at"], name: "index_teammates_on_last_terminated_at"
    t.index ["next_goal_position_id"], name: "index_teammates_on_next_goal_position_id"
    t.index ["organization_id"], name: "index_teammates_on_organization_id"
    t.index ["person_id", "organization_id"], name: "index_person_org_access_on_person_and_org", unique: true
    t.index ["person_id"], name: "index_teammates_on_person_id"
  end

  create_table "teams", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.string "name", null: false
    t.bigint "migrate_from_organization_id"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "department_id"
    t.string "team_type", default: "long_lived", null: false
    t.index ["company_id"], name: "index_teams_on_company_id"
    t.index ["deleted_at"], name: "index_teams_on_deleted_at"
    t.index ["department_id"], name: "index_teams_on_department_id"
    t.index ["migrate_from_organization_id"], name: "index_teams_on_migrate_from_organization_id", unique: true
    t.index ["team_type"], name: "index_teams_on_team_type"
  end

  create_table "third_party_object_associations", force: :cascade do |t|
    t.bigint "third_party_object_id", null: false
    t.string "associatable_type", null: false
    t.bigint "associatable_id", null: false
    t.string "association_type", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["associatable_type", "associatable_id", "association_type"], name: "index_third_party_associations_on_associatable_and_type", unique: true
    t.index ["associatable_type", "associatable_id"], name: "index_third_party_object_associations_on_associatable"
    t.index ["third_party_object_id", "association_type"], name: "index_third_party_associations_on_object_and_type"
    t.index ["third_party_object_id"], name: "index_third_party_object_associations_on_third_party_object_id"
  end

  create_table "third_party_objects", force: :cascade do |t|
    t.string "display_name", null: false
    t.string "third_party_name", null: false
    t.string "third_party_id", null: false
    t.string "third_party_object_type", null: false
    t.string "third_party_source", null: false
    t.bigint "organization_id", null: false
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "third_party_id", "third_party_source"], name: "index_third_party_objects_on_org_third_party_id_source", unique: true
    t.index ["organization_id", "third_party_source", "deleted_at"], name: "index_third_party_objects_on_org_source_deleted"
    t.index ["organization_id"], name: "index_third_party_objects_on_organization_id"
  end

  create_table "title_expectation_alignment_scores", force: :cascade do |t|
    t.bigint "title_id", null: false
    t.bigint "organization_id", null: false
    t.decimal "score", precision: 5, scale: 1
    t.jsonb "cells", default: [], null: false
    t.boolean "path_clarity", default: false, null: false
    t.datetime "calculated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["calculated_at"], name: "index_title_expectation_alignment_scores_on_calculated_at"
    t.index ["organization_id"], name: "index_title_expectation_alignment_scores_on_organization_id"
    t.index ["title_id"], name: "index_title_expectation_alignment_scores_on_title_id", unique: true
  end

  create_table "title_paths", force: :cascade do |t|
    t.bigint "from_title_id", null: false
    t.bigint "to_title_id", null: false
    t.string "path_type", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["from_title_id", "to_title_id"], name: "index_title_paths_on_from_and_to", unique: true
    t.index ["from_title_id"], name: "index_title_paths_on_from_title_id"
    t.index ["path_type"], name: "index_title_paths_on_path_type"
    t.index ["to_title_id"], name: "index_title_paths_on_to_title_id"
  end

  create_table "titles", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.bigint "position_major_level_id", null: false
    t.string "external_title", null: false
    t.text "alternative_titles"
    t.text "position_summary"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "department_id"
    t.datetime "deleted_at"
    t.text "job_description_disclaimer"
    t.text "work_environment"
    t.text "physical_requirements"
    t.text "travel"
    t.boolean "end_cap", default: false, null: false
    t.index ["company_id", "position_major_level_id", "external_title"], name: "index_titles_on_company_level_title_unique", unique: true
    t.index ["company_id"], name: "index_titles_on_company_id"
    t.index ["deleted_at"], name: "index_titles_on_deleted_at"
    t.index ["department_id"], name: "index_titles_on_department_id"
    t.index ["position_major_level_id"], name: "index_titles_on_position_major_level_id"
  end

  create_table "tracked_events", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.bigint "actor_person_id"
    t.string "event_type", null: false
    t.date "quarter_start", null: false
    t.integer "count", default: 1, null: false
    t.datetime "first_occurred_at", null: false
    t.datetime "last_occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_person_id"], name: "index_tracked_events_on_actor_person_id"
    t.index ["organization_id", "subject_type", "event_type", "quarter_start"], name: "index_tracked_events_on_org_subject_event_quarter"
    t.index ["organization_id"], name: "index_tracked_events_on_organization_id"
    t.index ["subject_type", "subject_id", "event_type", "actor_person_id", "quarter_start"], name: "index_tracked_events_on_bucket", unique: true, nulls_not_distinct: true
    t.index ["subject_type", "subject_id"], name: "index_tracked_events_on_subject"
  end

  create_table "user_preferences", force: :cascade do |t|
    t.bigint "person_id", null: false
    t.jsonb "preferences", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["person_id"], name: "index_user_preferences_on_person_id", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.string "whodunnit"
    t.datetime "created_at"
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.string "event", null: false
    t.text "object"
    t.jsonb "meta"
    t.text "object_changes"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  add_foreign_key "abilities", "departments"
  add_foreign_key "abilities", "organizations", column: "company_id"
  add_foreign_key "abilities", "people", column: "created_by_id"
  add_foreign_key "abilities", "people", column: "updated_by_id"
  add_foreign_key "ability_clarity_results", "og_consultations"
  add_foreign_key "ability_milestone_calibration_items", "abilities"
  add_foreign_key "ability_milestone_calibration_items", "ability_milestone_calibrations"
  add_foreign_key "ability_milestone_calibration_items", "teammates", column: "awarded_by_teammate_id"
  add_foreign_key "ability_milestone_calibrations", "teammates"
  add_foreign_key "ability_milestone_calibrations", "teammates", column: "manager_completed_by_teammate_id"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "addresses", "people"
  add_foreign_key "ask_og_messages", "ask_og_results"
  add_foreign_key "ask_og_results", "og_consultations"
  add_foreign_key "aspiration_check_ins", "aspirations"
  add_foreign_key "aspiration_check_ins", "maap_snapshots"
  add_foreign_key "aspiration_check_ins", "teammates"
  add_foreign_key "aspiration_expectation_alignment_scores", "aspirations"
  add_foreign_key "aspiration_expectation_alignment_scores", "organizations"
  add_foreign_key "aspirations", "departments"
  add_foreign_key "aspirations", "organizations", column: "company_id"
  add_foreign_key "assignment_abilities", "abilities"
  add_foreign_key "assignment_abilities", "assignments"
  add_foreign_key "assignment_check_ins", "assignments"
  add_foreign_key "assignment_check_ins", "maap_snapshots"
  add_foreign_key "assignment_check_ins", "teammates"
  add_foreign_key "assignment_clarity_recommendation_acceptances", "assignment_clarity_results"
  add_foreign_key "assignment_clarity_results", "og_consultations"
  add_foreign_key "assignment_expectation_alignment_scores", "assignments"
  add_foreign_key "assignment_expectation_alignment_scores", "organizations"
  add_foreign_key "assignment_flow_memberships", "assignment_flows"
  add_foreign_key "assignment_flow_memberships", "assignments"
  add_foreign_key "assignment_flow_memberships", "teammates", column: "added_by_id"
  add_foreign_key "assignment_flows", "organizations", column: "company_id"
  add_foreign_key "assignment_flows", "teammates", column: "created_by_id"
  add_foreign_key "assignment_flows", "teammates", column: "updated_by_id"
  add_foreign_key "assignment_outcomes", "assignments"
  add_foreign_key "assignment_supply_relationships", "assignments", column: "consumer_assignment_id"
  add_foreign_key "assignment_supply_relationships", "assignments", column: "supplier_assignment_id"
  add_foreign_key "assignment_survey_responses", "assignment_check_ins", column: "source_assignment_check_in_id"
  add_foreign_key "assignment_survey_responses", "assignments"
  add_foreign_key "assignment_survey_responses", "organizations"
  add_foreign_key "assignment_survey_responses", "teammates"
  add_foreign_key "assignment_tenures", "assignments"
  add_foreign_key "assignment_tenures", "teammates"
  add_foreign_key "assignments", "departments"
  add_foreign_key "assignments", "organizations", column: "company_id"
  add_foreign_key "billing_invoices", "organizations"
  add_foreign_key "blocks", "documents"
  add_foreign_key "bulk_downloads", "organizations", column: "company_id"
  add_foreign_key "bulk_downloads", "teammates", column: "downloaded_by_id"
  add_foreign_key "bulk_sync_events", "organizations"
  add_foreign_key "bulk_sync_events", "people", column: "creator_id"
  add_foreign_key "bulk_sync_events", "people", column: "initiator_id"
  add_foreign_key "check_in_completion_notification_batches", "notifications"
  add_foreign_key "check_in_completion_notification_batches", "organizations"
  add_foreign_key "check_in_completion_notification_batches", "teammates", column: "action_taker_teammate_id"
  add_foreign_key "check_in_completion_notification_batches", "teammates", column: "employee_teammate_id"
  add_foreign_key "check_in_completion_notification_batches", "teammates", column: "manager_teammate_id"
  add_foreign_key "check_in_period_brief_results", "og_consultations"
  add_foreign_key "clarity_album_documents", "clarity_albums"
  add_foreign_key "clarity_album_documents", "documents"
  add_foreign_key "clarity_albums", "clarity_albums", column: "parent_album_id"
  add_foreign_key "clarity_albums", "organizations"
  add_foreign_key "comments", "organizations"
  add_foreign_key "comments", "people", column: "creator_id"
  add_foreign_key "comments", "position_suggestions"
  add_foreign_key "company_label_preferences", "organizations", column: "company_id"
  add_foreign_key "departments", "departments", column: "parent_department_id"
  add_foreign_key "departments", "organizations", column: "company_id"
  add_foreign_key "departments", "position_eligibility_requirements", column: "minor_1_position_eligibility_requirement_id"
  add_foreign_key "departments", "position_eligibility_requirements", column: "minor_2_position_eligibility_requirement_id"
  add_foreign_key "departments", "position_eligibility_requirements", column: "minor_3_position_eligibility_requirement_id"
  add_foreign_key "document_draft_adopt_outcomes", "documents"
  add_foreign_key "document_draft_adopt_outcomes", "teammates", column: "author_teammate_id"
  add_foreign_key "document_draft_adopt_outcomes", "teammates", column: "publisher_teammate_id"
  add_foreign_key "document_drafts", "documents"
  add_foreign_key "document_drafts", "teammates", column: "company_teammate_id"
  add_foreign_key "document_links", "documents"
  add_foreign_key "document_reactions", "documents"
  add_foreign_key "document_reactions", "teammates", column: "company_teammate_id"
  add_foreign_key "documents", "organizations"
  add_foreign_key "documents", "teammates", column: "author_teammate_id"
  add_foreign_key "employment_tenures", "organizations", column: "company_id"
  add_foreign_key "employment_tenures", "positions"
  add_foreign_key "employment_tenures", "seats"
  add_foreign_key "employment_tenures", "teammates"
  add_foreign_key "employment_tenures", "teammates", column: "manager_teammate_id"
  add_foreign_key "engagement_health_statuses", "organizations"
  add_foreign_key "engagement_health_statuses", "teammates"
  add_foreign_key "engagement_health_weekly_rollups", "organizations"
  add_foreign_key "engagement_health_weekly_rollups", "teammates"
  add_foreign_key "external_project_caches", "teammates", column: "last_synced_by_teammate_id"
  add_foreign_key "feedback_request_question_clarity_results", "og_consultations"
  add_foreign_key "feedback_request_questions", "feedback_requests"
  add_foreign_key "feedback_request_responders", "feedback_requests"
  add_foreign_key "feedback_request_responders", "teammates"
  add_foreign_key "feedback_requests", "organizations", column: "company_id"
  add_foreign_key "feedback_requests", "teammates", column: "requestor_teammate_id"
  add_foreign_key "feedback_requests", "teammates", column: "subject_of_feedback_teammate_id"
  add_foreign_key "goal_associations", "goals"
  add_foreign_key "goal_check_ins", "goals"
  add_foreign_key "goal_check_ins", "people", column: "confidence_reporter_id"
  add_foreign_key "goal_linked_works", "goals"
  add_foreign_key "goal_linked_works", "teammates", column: "linked_by_id"
  add_foreign_key "goal_links", "goals", column: "child_id"
  add_foreign_key "goal_links", "goals", column: "parent_id"
  add_foreign_key "goals", "organizations", column: "company_id"
  add_foreign_key "goals", "teammates", column: "creator_id"
  add_foreign_key "huddle_feedbacks", "huddles"
  add_foreign_key "huddle_feedbacks", "teammates"
  add_foreign_key "huddle_participants", "huddles"
  add_foreign_key "huddle_participants", "teammates"
  add_foreign_key "huddles", "teams"
  add_foreign_key "interest_submissions", "people"
  add_foreign_key "job_description_acknowledgements", "employment_tenures"
  add_foreign_key "job_description_acknowledgements", "organizations"
  add_foreign_key "job_description_acknowledgements", "positions"
  add_foreign_key "job_description_acknowledgements", "teammates", column: "company_teammate_id"
  add_foreign_key "kudos_points_ledgers", "organizations"
  add_foreign_key "kudos_points_ledgers", "teammates", column: "company_teammate_id"
  add_foreign_key "kudos_redemptions", "kudos_rewards"
  add_foreign_key "kudos_redemptions", "organizations"
  add_foreign_key "kudos_redemptions", "teammates", column: "company_teammate_id"
  add_foreign_key "kudos_rewards", "organizations"
  add_foreign_key "kudos_transactions", "kudos_redemptions"
  add_foreign_key "kudos_transactions", "kudos_transactions", column: "triggering_transaction_id"
  add_foreign_key "kudos_transactions", "observable_moments"
  add_foreign_key "kudos_transactions", "observations"
  add_foreign_key "kudos_transactions", "organizations"
  add_foreign_key "kudos_transactions", "teammates", column: "company_teammate_banker_id"
  add_foreign_key "kudos_transactions", "teammates", column: "company_teammate_id"
  add_foreign_key "maap_proposal_links", "maap_proposals", column: "child_proposal_id"
  add_foreign_key "maap_proposal_links", "maap_proposals", column: "parent_proposal_id"
  add_foreign_key "maap_proposals", "organizations"
  add_foreign_key "maap_proposals", "teammates", column: "decided_by_id"
  add_foreign_key "maap_proposals", "teammates", column: "proposer_id"
  add_foreign_key "maap_snapshots", "organizations", column: "company_id"
  add_foreign_key "maap_snapshots", "teammates", column: "creator_company_teammate_id"
  add_foreign_key "maap_snapshots", "teammates", column: "employee_company_teammate_id"
  add_foreign_key "mcp_access_tokens", "people"
  add_foreign_key "mcp_access_tokens", "teammates", column: "company_teammate_id"
  add_foreign_key "mcp_oauth_access_tokens", "mcp_oauth_clients"
  add_foreign_key "mcp_oauth_access_tokens", "people"
  add_foreign_key "mcp_oauth_access_tokens", "teammates", column: "company_teammate_id"
  add_foreign_key "mcp_oauth_authorization_codes", "mcp_oauth_clients"
  add_foreign_key "mcp_oauth_authorization_codes", "people"
  add_foreign_key "mcp_oauth_authorization_codes", "teammates", column: "company_teammate_id"
  add_foreign_key "mcp_oauth_refresh_tokens", "mcp_oauth_clients"
  add_foreign_key "mcp_oauth_refresh_tokens", "people"
  add_foreign_key "mcp_oauth_refresh_tokens", "teammates", column: "company_teammate_id"
  add_foreign_key "milestone_award_cosign_invites", "feedback_requests"
  add_foreign_key "milestone_award_cosign_invites", "milestone_awards"
  add_foreign_key "milestone_award_cosign_invites", "teammates", column: "invitee_teammate_id"
  add_foreign_key "milestone_awards", "abilities"
  add_foreign_key "milestone_awards", "ability_milestone_calibration_items"
  add_foreign_key "milestone_awards", "organizations"
  add_foreign_key "milestone_awards", "teammates"
  add_foreign_key "milestone_awards", "teammates", column: "certifying_teammate_id"
  add_foreign_key "milestone_awards", "teammates", column: "cosigning_teammate_id"
  add_foreign_key "milestone_awards", "teammates", column: "moderator_teammate_id"
  add_foreign_key "missing_resource_requests", "missing_resources"
  add_foreign_key "missing_resource_requests", "people"
  add_foreign_key "notifications", "notifications", column: "main_thread_id"
  add_foreign_key "notifications", "notifications", column: "original_message_id"
  add_foreign_key "object_maintainers", "teammates", column: "added_by_id"
  add_foreign_key "observable_moments", "organizations", column: "company_id"
  add_foreign_key "observable_moments", "people", column: "created_by_id"
  add_foreign_key "observable_moments", "teammates", column: "primary_potential_observer_id"
  add_foreign_key "observable_moments", "teammates", column: "processed_by_teammate_id"
  add_foreign_key "observation_health_caches", "organizations"
  add_foreign_key "observation_health_caches", "teammates"
  add_foreign_key "observation_ratings", "observations"
  add_foreign_key "observations", "feedback_request_questions"
  add_foreign_key "observations", "goals", on_delete: :nullify
  add_foreign_key "observations", "observable_moments"
  add_foreign_key "observations", "observation_triggers"
  add_foreign_key "observations", "organizations", column: "company_id"
  add_foreign_key "observations", "people", column: "observer_id"
  add_foreign_key "observations", "teammates", column: "creator_company_teammate_id"
  add_foreign_key "observees", "observations"
  add_foreign_key "observees", "teammates"
  add_foreign_key "og_scorecard_metric_thresholds", "organizations", column: "company_id"
  add_foreign_key "ogo_quality_results", "og_consultations"
  add_foreign_key "ogo_search_results", "og_consultations"
  add_foreign_key "one_on_one_links", "teammates"
  add_foreign_key "organization_billing_settings", "organizations"
  add_foreign_key "organizations", "position_eligibility_requirements", column: "minor_1_position_eligibility_requirement_id"
  add_foreign_key "organizations", "position_eligibility_requirements", column: "minor_2_position_eligibility_requirement_id"
  add_foreign_key "organizations", "position_eligibility_requirements", column: "minor_3_position_eligibility_requirement_id"
  add_foreign_key "organizations", "teammates", column: "observable_moment_notifier_teammate_id"
  add_foreign_key "page_visits", "people"
  add_foreign_key "person_identities", "people"
  add_foreign_key "position_abilities", "abilities"
  add_foreign_key "position_abilities", "positions"
  add_foreign_key "position_assignments", "assignments"
  add_foreign_key "position_assignments", "positions"
  add_foreign_key "position_change_eligibility_results", "og_consultations"
  add_foreign_key "position_change_eligibility_results", "positions"
  add_foreign_key "position_check_ins", "employment_tenures"
  add_foreign_key "position_check_ins", "maap_snapshots"
  add_foreign_key "position_check_ins", "teammates"
  add_foreign_key "position_clarity_results", "og_consultations"
  add_foreign_key "position_expectation_alignment_scores", "organizations"
  add_foreign_key "position_expectation_alignment_scores", "positions"
  add_foreign_key "position_levels", "position_major_levels"
  add_foreign_key "position_suggestion_assignment_links", "assignments"
  add_foreign_key "position_suggestion_assignment_links", "position_suggestions"
  add_foreign_key "position_suggestion_assignment_links", "teammates", column: "last_modified_by_id"
  add_foreign_key "position_suggestion_assignment_outcomes", "position_suggestion_assignments"
  add_foreign_key "position_suggestion_assignments", "assignments", column: "source_assignment_id"
  add_foreign_key "position_suggestion_assignments", "position_suggestions"
  add_foreign_key "position_suggestion_assignments", "teammates", column: "last_modified_by_id"
  add_foreign_key "position_suggestion_milestones", "position_suggestions"
  add_foreign_key "position_suggestion_milestones", "teammates", column: "last_modified_by_id"
  add_foreign_key "position_suggestion_milestones", "teammates", column: "processed_by_id"
  add_foreign_key "position_suggestion_participants", "position_suggestions"
  add_foreign_key "position_suggestion_participants", "teammates", column: "company_teammate_id"
  add_foreign_key "position_suggestions", "organizations"
  add_foreign_key "position_suggestions", "positions"
  add_foreign_key "position_suggestions", "teammates", column: "closed_by_id"
  add_foreign_key "position_suggestions", "teammates", column: "opened_by_id"
  add_foreign_key "positions", "position_eligibility_requirements"
  add_foreign_key "positions", "position_levels"
  add_foreign_key "positions", "titles"
  add_foreign_key "possible_observation_consults", "organizations"
  add_foreign_key "possible_observation_consults", "teammates", column: "creator_company_teammate_id"
  add_foreign_key "possible_observation_slack_search_batches", "possible_observation_slack_searches"
  add_foreign_key "possible_observation_slack_searches", "organizations"
  add_foreign_key "possible_observation_slack_searches", "teammates", column: "creator_company_teammate_id"
  add_foreign_key "possible_observation_slack_searches", "teammates", column: "subject_company_teammate_id"
  add_foreign_key "prompt_answers", "prompt_questions"
  add_foreign_key "prompt_answers", "prompts"
  add_foreign_key "prompt_answers", "teammates", column: "updated_by_company_teammate_id"
  add_foreign_key "prompt_goals", "goals"
  add_foreign_key "prompt_goals", "prompts"
  add_foreign_key "prompt_questions", "prompt_templates"
  add_foreign_key "prompt_templates", "organizations", column: "company_id"
  add_foreign_key "prompts", "prompt_templates"
  add_foreign_key "prompts", "teammates", column: "company_teammate_id"
  add_foreign_key "protect_flow_nudge_results", "og_consultations"
  add_foreign_key "required_assignment_known_for_nows", "assignments"
  add_foreign_key "required_assignment_known_for_nows", "positions"
  add_foreign_key "required_assignment_known_for_nows", "teammates"
  add_foreign_key "required_assignment_known_for_nows", "teammates", column: "acknowledged_by_teammate_id"
  add_foreign_key "search_query_logs", "organizations"
  add_foreign_key "search_query_logs", "teammates", column: "company_teammate_id"
  add_foreign_key "seat_titles", "seats"
  add_foreign_key "seat_titles", "titles"
  add_foreign_key "seats", "seats", column: "reports_to_seat_id"
  add_foreign_key "seats", "teams"
  add_foreign_key "seats", "titles"
  add_foreign_key "slack_configurations", "organizations"
  add_foreign_key "slack_configurations", "people", column: "created_by_id"
  add_foreign_key "slack_ogo_extraction_memos", "teammates", column: "subject_company_teammate_id"
  add_foreign_key "slack_pogo_auto_refresh_enrollments", "organizations"
  add_foreign_key "slack_pogo_auto_refresh_enrollments", "teammates", column: "runner_company_teammate_id"
  add_foreign_key "slack_pogo_auto_refresh_enrollments", "teammates", column: "subject_company_teammate_id"
  add_foreign_key "slack_possible_observations", "organizations"
  add_foreign_key "slack_possible_observations", "possible_observation_slack_search_batches"
  add_foreign_key "slack_possible_observations", "possible_observation_slack_searches"
  add_foreign_key "slack_possible_observations", "teammates", column: "dismissed_by_company_teammate_id"
  add_foreign_key "slack_possible_observations", "teammates", column: "subject_company_teammate_id"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "talent_density_stances", "organizations", column: "company_id"
  add_foreign_key "talent_density_stances", "people", column: "stance_set_by_id"
  add_foreign_key "talent_density_stances", "teammates", column: "company_teammate_id"
  add_foreign_key "team_asana_links", "teams"
  add_foreign_key "team_assignment_coverers", "team_assignment_needs"
  add_foreign_key "team_assignment_coverers", "teammates", column: "company_teammate_id"
  add_foreign_key "team_assignment_needs", "assignments"
  add_foreign_key "team_assignment_needs", "teams"
  add_foreign_key "team_members", "teammates", column: "company_teammate_id"
  add_foreign_key "team_members", "teams"
  add_foreign_key "team_primary_outcomes", "assignment_outcomes"
  add_foreign_key "team_primary_outcomes", "teams"
  add_foreign_key "teammate_growth_results", "og_consultations"
  add_foreign_key "teammate_identities", "teammates"
  add_foreign_key "teammate_milestones", "abilities"
  add_foreign_key "teammate_milestones", "milestone_awards"
  add_foreign_key "teammate_milestones", "teammates"
  add_foreign_key "teammate_milestones", "teammates", column: "certifying_teammate_id"
  add_foreign_key "teammate_milestones", "teammates", column: "published_by_teammate_id"
  add_foreign_key "teammate_milestones", "teammates", column: "told_in_person_by_teammate_id"
  add_foreign_key "teammate_name_aliases", "teammates"
  add_foreign_key "teammate_name_aliases", "teammates", column: "created_by_company_teammate_id"
  add_foreign_key "teammates", "organizations"
  add_foreign_key "teammates", "people"
  add_foreign_key "teammates", "positions", column: "next_goal_position_id"
  add_foreign_key "teams", "departments"
  add_foreign_key "teams", "organizations", column: "company_id"
  add_foreign_key "third_party_object_associations", "third_party_objects"
  add_foreign_key "third_party_objects", "organizations"
  add_foreign_key "title_expectation_alignment_scores", "organizations"
  add_foreign_key "title_expectation_alignment_scores", "titles"
  add_foreign_key "title_paths", "titles", column: "from_title_id"
  add_foreign_key "title_paths", "titles", column: "to_title_id"
  add_foreign_key "titles", "departments"
  add_foreign_key "titles", "organizations", column: "company_id"
  add_foreign_key "titles", "position_major_levels"
  add_foreign_key "tracked_events", "organizations"
  add_foreign_key "tracked_events", "people", column: "actor_person_id"
  add_foreign_key "user_preferences", "people"
end
