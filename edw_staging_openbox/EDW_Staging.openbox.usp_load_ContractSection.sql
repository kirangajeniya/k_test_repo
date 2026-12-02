-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_ContractSection


CREATE PROCEDURE openbox.usp_load_ContractSection
AS
    SET NOCOUNT ON;
	
    DECLARE @vs_process_name VARCHAR(100) ,
        @vn_last_processed_event_id BIGINT ,
        @vn_max_event_id BIGINT ,
        @vdt_process_start_datetime DATETIME ,
        @vdt_process_end_datetime DATETIME ,
        @vn_rows_processed BIGINT ,
        @vdt_data_datetime DATETIME ,
        @vs_user_message VARCHAR(8000) ,
        @vn_error INT ,
        @vn_error_severity INT ,
        @vn_error_state INT ,
        @vs_object_name VARCHAR(50);

    SET @vn_error = 0;
    SET @vs_process_name = OBJECT_SCHEMA_NAME(@@PROCID) + '.'
        + OBJECT_NAME(@@PROCID);
    SET @vn_rows_processed = 0;
    SET @vdt_process_start_datetime = CURRENT_TIMESTAMP;

    BEGIN TRY 

        BEGIN TRANSACTION; 

        TRUNCATE TABLE EDW_Staging.openbox.ContractSection;

        INSERT  INTO EDW_Staging.openbox.ContractSection
                ( lpolicysectionkey ,
                  lOriginalPolicySectionKey ,
                  lpolicykey ,
                  Kalido_TransactionDateTime ,
                  EndDate ,
                  DateReceived ,
                  OriginalCurrency ,
                  PolicyCode ,
                  SectionCode ,
                  SectionDetailCode ,
                  SectionDetailEndorsementNumber ,
                  SectionPremiumTotal ,
                  SectionPremium ,
                  SectionPremiumTotalUSD ,
                  SectionPremiumUSD ,
                  SectionExchangeRate ,
                  Written_Premium_Update_Day_ ,
                  LAST_UPDT ,
                  TRTY_NO ,
                  UW_YR ,
                  CNTRCT_SEC_NBR ,
                  CNTRCT_SEC_NAME ,
                  CONTRACT_NBR ,
                  CNTRCT_SEC_TYPE ,
                  TRTY_TYP ,
                  SUNST ,
                  SUNST_MO ,
                  SUBJ_PREM ,
                  MAX_PLCY_LMT_AMT ,
                  PLCY_LEN_MAX ,
                  PLCY_LEN_AVG ,
                  PLCY_RETRO_DT_MAX ,
                  PLCY_RETRO_DT_AVG ,
                  EXT_RPT_PRD_MONTH_MAX ,
                  EXT_RPT_PRD_MONTH_AVG ,
                  CMN_PLCY_INCEPT_MAX ,
                  CMN_PLCY_EXPR_MAX ,
                  PREM_CLMS_PCT ,
                  PREM_OCC_PCT ,
                  MAX_PLCY_LMT_CLM ,
                  MAX_PLCY_LMT_OCC ,
                  APP_LMT ,
                  ACTL_SGN_LN_PCT ,
                  EST_LOSS ,
                  STD_DEV ,
                  SEC_NAME ,
                  RELCT_FCT ,
                  FXD_RT_EXCH ,
                  ACCM_LMT ,
                  TRTY_LMT_AMT ,
                  RTN_AMT ,
                  AWAC_LMT_AMT ,
                  CO_INSR_FCT ,
                  APPLY_LMT ,
                  ADJ_DT_FROM ,
                  ADJ_DT_TO ,
                  RT ,
                  PAYBACK ,
                  EXPCT_LOSS_RATIO ,
                  RT_LN ,
                  EXPCT_MRGN ,
                  CAT_MOD_TYPE ,
                  CAT_MOD_VER ,
                  INIT_BASE_CURR ,
                  CEDNG_COMM_FLAT_PCT ,
                  CEDNG_COMM_OVRRD_ORIG_PLS ,
                  CEDNG_COMM_OVRRD_OF ,
                  CEDNG_COMM_OVRRD_NOT_EXCD ,
                  CEDNG_COMM_OVRRD_PCT_OF ,
                  CEDNG_COMM_PREM_TAX ,
                  CEDNG_COMM_SURVEY_FEE_PCT ,
                  BRKRG_PCT ,
                  BRKRG_OF ,
                  BRKRG_CURR ,
                  NO_CLM_BONUS_PCT ,
                  NO_CLM_BONUS_DT ,
                  RPRT_FREQ_CD ,
                  RPRT_FREQ_TXT ,
                  ANN_RPTD_LOSS_RES ,
                  PREM_ADJ_DT ,
                  RPRT_DAYS ,
                  PREM_CURR ,
                  REM_DAYS ,
                  DPST_PREM ,
                  NBR_INSTL ,
                  MIN_PREM ,
                  CNFRM_DAYS ,
                  PREM_WRRNT_DAYS ,
                  SUB_PREM_TYPE ,
                  GRSS_UP_PREM_PCT ,
                  SEC_AGG_LMT_DESC ,
                  SEC_AGG_LMT_AMT ,
                  SEC_AGG_LMT_PCT ,
                  SEC_AGG_LMT_PCT_PREM ,
                  SEC_AGG_LMT_AMT_CENT_PCT ,
                  SEC_AGG_LMT_AWAC_AMT ,
                  SEC_OCC_LMT_DESC ,
                  SEC_OCC_LMT_AMT ,
                  SEC_OCC_LMT_PCT ,
                  SEC_OCC_LMT_PCT_PREM ,
                  SEC_OCC_LMT_AMT_CENT_PCT ,
                  SEC_OCC_LMT_AWAC_AMT ,
                  SEC_ANN_AGG_LMT_DESC ,
                  SEC_ANN_AGG_LMT_AMT ,
                  SEC_ANN_AGG_LMT_PCT ,
                  SEC_ANN_AGG_LMT_PCT_PREM ,
                  SEC_ANN_AGG_AWAC_AMT_CENT_PCT ,
                  SEC_ANN_AGG_AWAC_AMT ,
                  SEC_CUR_LOSS_CAP_LMT_DESC ,
                  SEC_CUR_LOSS_CAP_LMT_AMT ,
                  SEC_CUR_LOSS_CAP_LMT_PCT ,
                  SEC_CUR_LOSS_CAP_LMT_PCT_PREM ,
                  SEC_CUR_LOSS_AMT_CENT_PCT ,
                  SEC_CUR_LOSS_AWAC_AMT ,
                  SEC_FRNCHS_MIN_AMT ,
                  SEC_FRNCHS_MAX_AMT ,
                  SEC_FRNCHS_EST_AMT ,
                  SEC_WRRNT_RSK_PRG ,
                  SEC_WRRNT_INDSTR_LOSS ,
                  SEC_LC_LOSS_RATIO_BGN_PCT ,
                  SEC_LC_LOSS_RATIO_END_PCT ,
                  SEC_LC_EXCSS_RT_BGN_PCT ,
                  SEC_LC_EXCSS_RT_END_PCT ,
                  SEC_LC_CC_TKBK_BEG_PCT ,
                  SEC_LP_LOSS_RATIO_BGN_PCT ,
                  SEC_LP_LOSS_RATIO_END ,
                  SEC_LP_CC_TKBK_BGN_PCT ,
                  SEC_XPL_DESC ,
                  SEC_XPL_OCC_LMT ,
                  SEC_XPL_PCT ,
                  SEC_XPL_ANN_AGG ,
                  SEC_ECO_DESC ,
                  SEC_ECO_OCC_LMT ,
                  SEC_ECO_PCT ,
                  SEC_ECO_ANN_AGG ,
                  SEC_INDXN_CLSE_INDX ,
                  SEC_INDXN_CLSE_DT ,
                  SEC_INDXN_CLSE_MRGN ,
                  SEC_INDXN_CLSE_INDX_NM ,
                  SEC_INDXN_CLSE_CURR ,
                  SEC_INDXN_CLSE_TYP ,
                  REINSTMT_NBR_ALLWD ,
                  REINSTMT_FREE ,
                  REINSTMT_PRO_RATA_TIME ,
                  REINSTMT_TIME_SUB_MIN_PCT ,
                  REINSTMT_PRO_RATA_AMT ,
                  REINSTMT_PREM_PCT ,
                  REINSTMT_BRKR_PCT ,
                  REINSTMT_ADDN_PREM_ID ,
                  REINSTMT_PYBL_AS ,
                  REINSTMT_PYBL_AMT ,
                  REINSTMT_PYBL_PCT ,
                  REINSTMT_EXTRA_COND ,
                  LYR_CD ,
                  SIR_CD ,
                  ALAE_CD ,
                  RT_BASIS_CD ,
                  SUNST_CLSE_CD ,
                  LOSS_PRD_CD ,
                  LOSS_BASIS_CD ,
                  ATTACH_BASIS_CD ,
                  PREM_ADJ_FREQ_CD ,
                  TRTY_TYPE_CD ,
                  RI_COV_CD ,
                  SEC_PROFIT_COMM_TYPE ,
                  SEC_COMM_PCT ,
                  SEC_MGMT_EXPNS_AFTR ,
                  SEC_MGMT_BASE ,
                  SEC_PC_ADJ_FRST_DT ,
                  SEC_PC_ADJ_FNL_DT ,
                  SEC_PC_ADJ_FREQ ,
                  NBR_SLIDES ,
                  MIN_COMM ,
                  MIN_COMM_AT ,
                  PREM_BASIS ,
                  PREM_BASIS_SLDNG_COMM ,
                  PREM_BASIS_SLDNG_EVERY ,
                  PROV_COMM ,
                  MAX_COMM ,
                  DEFCT_ATTACH_PT ,
                  CRDT_ATTACH_PT ,
                  LMT_CURR_CD ,
                  CNTRCT_SEC_REF ,
                  CNTRCT_SEC_STATUS

                )
                SELECT  lPolicySectionKey = PS.lPolicySectionKey ,
                        lOriginalPolicySectionKey = PS.lOriginalPolicySectionKey ,
                        lPolicyKey = CC.lPolicyKey ,
                        Kalido_TransactionDateTime = CC.INCEPT_DT ,
                        ENDDATE = CC.EndDate ,
                        DateReceived = CC.ACTIVE_DT ,
                        OriginalCurrency = COALESCE(NULLIF(LTRIM(RTRIM(OCURR.OrigCurrencyCode)),
                                                           ''), '-9999') ,
                        PolicyCode = CC.PolicyCode ,
                        SectionCode = CONVERT(VARCHAR(200), 'LS'
                        + CONVERT(VARCHAR, lPolicySectionKey)) ,
                        SectionDetailCode = CONVERT(VARCHAR, 'LSD'
                        + CONVERT(VARCHAR, lPolicySectionKey)) ,
                        SectionDetailEndorsementNumber = CC.TIRS_UW_VER_NBR ,
                        SectionPremiumTotal = ISNULL(CONVERT(NUMERIC(18, 2), ( PS.dTotalRatedPremium )),
                                                     0) ,
                        SectionPremium = ISNULL(CONVERT(NUMERIC(18, 2), ( PS.dTotalRatedPremium
                                                              * dActualEstimatedLinePC )
                                                / 100), 0) ,---Can be obtained directly from PolicyLiabilities
                        SectionPremiumTotalUSD = ISNULL(CONVERT(NUMERIC(18, 2), ( (PS.dTotalRatedPremium
                                                              / ( PS.dSectionPremiumROE )) )),
                                                        0) ,
                        SectionPremiumUSD = ISNULL(CONVERT(NUMERIC(18, 2), ( ( PS.dTotalRatedPremium
                                                              * PS.dActualEstimatedLinePC )
                                                              / ( PS.dSectionPremiumROE
                                                              * 100 ) )), 0) ,
                        SectionExchangeRate = CONVERT(NUMERIC(18, 8), PS.dSectionPremiumROE) ,
                        Written_Premium_Update_Day_ = SUBSTRING(CC.LAST_UPDT,
                                                              7, 4) + 'M'
                        + SUBSTRING(CC.LAST_UPDT, 1, 2) + 'D'
                        + SUBSTRING(CC.LAST_UPDT, 4, 2) ,
                        LAST_UPDT = CC.LAST_UPDT ,
                        TRTY_NO = CC.TRTY_NO ,
                        UW_YR = CC.UW_YR ,
                        CNTRCT_SEC_NBR = CONVERT(VARCHAR(200), CC.CONTRACT_NBR
                        + CONVERT(VARCHAR, PS.lOriginalPolicySectionKey)) ,
                        CNTRCT_SEC_NAME = COALESCE(PS.sSectionDescription,
                                                   CC.CONTRACT_NAME, 'Unknown') ,
                        CONTRACT_NBR = CC.CONTRACT_NBR ,
                        CNTRCT_SEC_TYPE = PS.sTypeOfSection ,
                        TRTY_TYP = PS.sTypeOfSection ,
                        SUNST = NULL ,
                        SUNST_MO = COALESCE(NULLIF(CONVERT(VARCHAR(200), PA.dtSunset, 101),
                                                   ''), '01/01/1900') ,
                        SUBJ_PREM = 0 ,
                        MAX_PLCY_LMT_AMT = PA.dTotalLimit ,
                        PLCY_LEN_MAX = NULL ,
                        PLCY_LEN_AVG = NULL ,
                        PLCY_RETRO_DT_MAX = COALESCE(NULLIF(CONVERT(VARCHAR(200), PA.dtRetroDate, 101),
                                                            ''), '01/01/1900') ,--isnull(PA.dtRetroDate,'01/01/1900')
                        PLCY_RETRO_DT_AVG = COALESCE(NULLIF(CONVERT(VARCHAR(200), PA.dtRetroDate, 101),
                                                            ''), '01/01/1900') ,
                        EXT_RPT_PRD_MONTH_MAX = NULL ,
                        EXT_RPT_PRD_MONTH_AVG = NULL ,
                        CMN_PLCY_INCEPT_MAX = '01/01/1900' ,
                        CMN_PLCY_EXPR_MAX = '01/01/1900' ,
                        PREM_CLMS_PCT = '100.000' ,
                        PREM_OCC_PCT = NULL ,
                        MAX_PLCY_LMT_CLM = PS.dClaimlimit ,
                        MAX_PLCY_LMT_OCC = PS.dOccurrenceLimit ,
                        APP_LMT = 'N' ,
                        ACTL_SGN_LN_PCT = CONVERT(VARCHAR, PS.dActualSignedLinePC) ,
                        EST_LOSS = NULL ,
                        STD_DEV = NULL ,
                        SEC_NAME = PS.sTypeOfSection ,
                        RELCT_FCT = NULL ,
                        FXD_RT_EXCH = NULL ,
                        ACCM_LMT = 'Y' ,
                        TRTY_LMT_AMT = PA.dTotalLimit ,
                        RTN_AMT = PS.dRetention ,
                        AWAC_LMT_AMT = CONVERT(VARCHAR, ( CONVERT(NUMERIC(18,
                                                              2), dTechnicalExposure) )) ,	--PS.dLimit * (dActualEstimatedLinePC/100)---ask Richard dosoo
                        CO_INSR_FCT = CONVERT(VARCHAR, PS.dCoInsurancePC) ,
                        APPLY_LMT = 'N' ,
                        ADJ_DT_FROM = COALESCE(NULLIF(CONVERT(VARCHAR(200), PS.dtAdjustableDueDate, 101),
                                                      ''), '01/01/1900') ,--PS.dtAdjustableDueDate
                        ADJ_DT_TO = '01/01/1900',--NULL ,
                        RT = '01/01/1900' ,
                        PAYBACK = '0' ,
                        EXPCT_LOSS_RATIO = NULL ,
                        RT_LN = NULL ,
                        EXPCT_MRGN = NULL ,
                        CAT_MOD_TYPE = NULL ,
                        CAT_MOD_VER = NULL ,
                        INIT_BASE_CURR = NULL ,
                        CEDNG_COMM_FLAT_PCT = CONVERT(VARCHAR, PS.dCommissionPC) ,
                        CEDNG_COMM_OVRRD_ORIG_PLS = NULL ,
                        CEDNG_COMM_OVRRD_OF = NULL ,
                        CEDNG_COMM_OVRRD_NOT_EXCD = NULL ,
                        CEDNG_COMM_OVRRD_PCT_OF = NULL ,
                        CEDNG_COMM_PREM_TAX = NULL ,
                        CEDNG_COMM_SURVEY_FEE_PCT = NULL ,
                        BRKRG_PCT = CONVERT(VARCHAR, PS.dBrokeragePC) ,
                        BRKRG_OF = NULL ,
                        BRKRG_CURR = NULL ,
                        NO_CLM_BONUS_PCT = NULL ,
                        NO_CLM_BONUS_DT = '01/01/1900' ,
                        RPRT_FREQ_CD = 'Q' ,
                        RPRT_FREQ_TXT = 'Quarterly' ,
                        ANN_RPTD_LOSS_RES = 'N' ,
                        PREM_ADJ_DT = '01/01/1900' ,
                        RPRT_DAYS = '0' ,
                        PREM_CURR = COALESCE(NULLIF(LTRIM(RTRIM(OCURR.OrigCurrencyCode)),
                                                    ''), '-9999') ,
                        REM_DAYS = '0' ,
                        DPST_PREM = CONVERT(VARCHAR(200), ISNULL(dTotalDepositPremium,
                                                              0.00)) ,
                        NBR_INSTL = CONVERT(VARCHAR, PS.nFixedInstalmentNumber) ,
                        MIN_PREM = CONVERT(VARCHAR(200), ISNULL(PS.dTotalMinimumPremium,
                                                              0.00)) ,
                        CNFRM_DAYS = NULL ,
                        PREM_WRRNT_DAYS = NULL ,
                        SUB_PREM_TYPE = NULL ,
                        GRSS_UP_PREM_PCT = '0.000000' ,
                        SEC_AGG_LMT_DESC = NULL ,
                        SEC_AGG_LMT_AMT = NULL ,
                        SEC_AGG_LMT_PCT = NULL ,
                        SEC_AGG_LMT_PCT_PREM = NULL ,
                        SEC_AGG_LMT_AMT_CENT_PCT = NULL ,
                        SEC_AGG_LMT_AWAC_AMT = NULL ,
                        SEC_OCC_LMT_DESC = NULL ,
                        SEC_OCC_LMT_AMT = NULL ,
                        SEC_OCC_LMT_PCT = NULL ,
                        SEC_OCC_LMT_PCT_PREM = NULL ,
                        SEC_OCC_LMT_AMT_CENT_PCT = NULL ,
                        SEC_OCC_LMT_AWAC_AMT = NULL ,
                        SEC_ANN_AGG_LMT_DESC = NULL ,
                        SEC_ANN_AGG_LMT_AMT = NULL ,
                        SEC_ANN_AGG_LMT_PCT = NULL ,
                        SEC_ANN_AGG_LMT_PCT_PREM = NULL ,
                        SEC_ANN_AGG_AWAC_AMT_CENT_PCT = NULL ,
                        SEC_ANN_AGG_AWAC_AMT = NULL ,
                        SEC_CUR_LOSS_CAP_LMT_DESC = NULL ,
                        SEC_CUR_LOSS_CAP_LMT_AMT = NULL ,
                        SEC_CUR_LOSS_CAP_LMT_PCT = NULL ,
                        SEC_CUR_LOSS_CAP_LMT_PCT_PREM = NULL ,
                        SEC_CUR_LOSS_AMT_CENT_PCT = NULL ,
                        SEC_CUR_LOSS_AWAC_AMT = NULL ,
                        SEC_FRNCHS_MIN_AMT = NULL ,
                        SEC_FRNCHS_MAX_AMT = NULL ,
                        SEC_FRNCHS_EST_AMT = NULL ,
                        SEC_WRRNT_RSK_PRG = NULL ,
                        SEC_WRRNT_INDSTR_LOSS = NULL ,
                        SEC_LC_LOSS_RATIO_BGN_PCT = CONVERT(VARCHAR, PS.dLossRatioBeginPC) ,
                        SEC_LC_LOSS_RATIO_END_PCT = CONVERT(VARCHAR, PS.dLossRatioEndPC) ,
                        SEC_LC_EXCSS_RT_BGN_PCT = NULL ,
                        SEC_LC_EXCSS_RT_END_PCT = NULL ,
                        SEC_LC_CC_TKBK_BEG_PCT = NULL ,
                        SEC_LP_LOSS_RATIO_BGN_PCT = NULL ,
                        SEC_LP_LOSS_RATIO_END = NULL ,
                        SEC_LP_CC_TKBK_BGN_PCT = NULL ,
                        SEC_XPL_DESC = NULL ,
                        SEC_XPL_OCC_LMT = NULL ,
                        SEC_XPL_PCT = NULL ,
                        SEC_XPL_ANN_AGG = NULL ,
                        SEC_ECO_DESC = NULL ,
                        SEC_ECO_OCC_LMT = NULL ,
                        SEC_ECO_PCT = NULL ,
                        SEC_ECO_ANN_AGG = NULL ,
                        SEC_INDXN_CLSE_INDX = NULL ,
                        SEC_INDXN_CLSE_DT = '01/01/1900' ,
                        SEC_INDXN_CLSE_MRGN = NULL ,
                        SEC_INDXN_CLSE_INDX_NM = NULL ,
                        SEC_INDXN_CLSE_CURR = NULL ,
                        SEC_INDXN_CLSE_TYP = NULL ,
                        REINSTMT_NBR_ALLWD = CONVERT(VARCHAR, PS.nTotalNoReinstatements) ,
                        REINSTMT_FREE = NULL ,
                        REINSTMT_PRO_RATA_TIME = NULL ,
                        REINSTMT_TIME_SUB_MIN_PCT = NULL ,
                        REINSTMT_PRO_RATA_AMT = NULL ,
                        REINSTMT_PREM_PCT = NULL ,
                        REINSTMT_BRKR_PCT = NULL ,
                        REINSTMT_ADDN_PREM_ID = NULL ,
                        REINSTMT_PYBL_AS = NULL ,
                        REINSTMT_PYBL_AMT = NULL ,
                        REINSTMT_PYBL_PCT = NULL ,
                        REINSTMT_EXTRA_COND = NULL ,
                        LYR_CD = '-9999' ,
                        SIR_CD = '-9999' ,
                        ALAE_CD = '-9999' ,
                        RT_BASIS_CD = '1' ,
                        SUNST_CLSE_CD = '-9999' ,
                        LOSS_PRD_CD = '-9999' ,
                        LOSS_BASIS_CD = '-9999' ,
                        ATTACH_BASIS_CD = '3' ,
                        PREM_ADJ_FREQ_CD = '-9999' ,--Refer questions list ps.lAdjustmentFrequencyKey,---lookup
                        TRTY_TYPE_CD = ISNULL(MOP.TRTY_TYPE_CD, '-9999') ,--lookup
                        RI_COV_CD = '1' ,
                        SEC_PROFIT_COMM_TYPE = NULL ,
                        SEC_COMM_PCT = NULL ,
                        SEC_MGMT_EXPNS_AFTR = NULL ,
                        SEC_MGMT_BASE = NULL ,
                        SEC_PC_ADJ_FRST_DT = '01/01/1900' ,
                        SEC_PC_ADJ_FNL_DT = '01/01/1900' ,
                        SEC_PC_ADJ_FREQ = NULL ,
                        NBR_SLIDES = NOS.sNumberofSlides ,---lookup
                        MIN_COMM = NULL ,
                        MIN_COMM_AT = NULL ,
                        PREM_BASIS = TORE.RT_BASIS_NAME ,--lookup
                        PREM_BASIS_SLDNG_COMM = CONVERT(VARCHAR, PS.dSlidingCommission) ,
                        PREM_BASIS_SLDNG_EVERY = NULL ,
                        PROV_COMM = CONVERT(VARCHAR, PS.dProvisionalCommission) ,
                        MAX_COMM = PS.dCommissionMaxLossRatio ,---ckeck this
                        DEFCT_ATTACH_PT = NULL ,
                        CRDT_ATTACH_PT = NULL ,
                        LMT_CURR_CD = 'USD' ,---COALESCE(NULLIF(LTRIM(RTRIM(LCURR.OrigCurrencyCode)),''),'-9999'),
                        CNTRCT_SEC_REF = COALESCE(PS.sSectionReference,
                                                  'Uncoded') ,
                        CNTRCT_SEC_STATUS = COALESCE(ESM.sEntityStateMember,
                                                     'Uncoded')
                FROM    EDW_Staging.openbox.Contract CC
                        INNER JOIN SRC_LLOYDS_DB.dbo.PolicyActivity PA ON CC.lPolicyActivityKey = PA.lPolicyActivityKey
                        INNER JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON PA.lPolicyActivityKey = PS.lPolicyActivityKey          
---LKPS
                        INNER JOIN SRC_LLOYDS_DB.dbo.EntityInstanceStates EIS ON EIS.lInstanceKey = PS.lPolicySectionKey
                        INNER JOIN SRC_LLOYDS_DB.dbo.EntitystateMembers ESM ON ESM.lEntityStateMemberKey = EIS.lEntityStateMemberKey
                        LEFT JOIN EDW_Staging.openbox.TreatyType MOP ON PA.lTypeOfClientMOPKey = MOP.lClientMOPKey
                        LEFT JOIN EDW_Staging.openbox.OriginalCurrency OCURR ON PS.lSectionPremiumCcyKey = OCURR.lCurrencyKey
                        LEFT JOIN EDW_Staging.openbox.OriginalCurrency LCURR ON PS.lPSLimitCcyKey = LCURR.lCurrencyKey
                        LEFT JOIN EDW_Staging.openbox.RateBasis TORE ON PS.lRatingBasisKey = TORE.lTypeOfRatingElementKey
                        LEFT JOIN SRC_LLOYDS_DB.dbo.NumberofSlides NOS ---No equivalent staging table for this
                        ON PS.lNumberofSlidesKey = NOS.lNumberofSlidesKey
                WHERE   EIS.lEntityKey = 614
                        AND ESM.sEntityStateMember <> 'VOID'---Per Dan all void PolicySections should not be loaded




/******************************************

Update Limits AGG and OCC
******************************************/


;
        WITH    CTE_LimitsSection
                  AS ( SELECT   lPolicySectionKey ,
                                LimitAmount ,
                                LimitAmountUSD ,
                                ExposureAmount ,
                                ExposureAmountUSD ,
                                ExcessAmount ,
                                ExcessAmountUSD ,
                                Deductible ,
                                DeductibleUSD ,
                                bIsAggregateLimit
                       FROM     ( SELECT    lPolicySectionKey = lPolicySectionKey ,
                                            LimitAmount = COALESCE(CONVERT(VARCHAR, CAST(PSL.dLimit AS DECIMAL(18,
                                                              2))), '0') ,--from policylimit
                                            LimitAmountUSD = COALESCE(CONVERT(VARCHAR, CAST(( PSL.dLimit
                                                              / currency.DROE ) AS DECIMAL(18,
                                                              2))), '0') ,--from policylimit
                                            ExposureAmount = COALESCE(CONVERT(VARCHAR, CAST(PSL.dExposureT AS DECIMAL(18,
                                                              2))), '0') ,--from policylimit
                                            ExposureAmountUSD = COALESCE(CONVERT(VARCHAR, CAST(( PSL.dExposureT
                                                              / currency.DROE ) AS DECIMAL(18,
                                                              2))), '0') ,--from policylimit
                                            ExcessAmount = COALESCE(CONVERT(VARCHAR, CAST(PSL.dExcessOf AS DECIMAL(18,
                                                              2))), '0') ,--from policylimit
                                            ExcessAmountUSD = COALESCE(CONVERT(VARCHAR, CAST(( PSL.dExcessOf
                                                              / currency.DROE ) AS DECIMAL(18,
                                                              2))), '0') ,--from policylimit
                                            Deductible = COALESCE(CONVERT(VARCHAR, CAST(PSL.dDeductible AS DECIMAL(18,
                                                              2))), '0') ,--from policylimit
                                            DeductibleUSD = COALESCE(CONVERT(VARCHAR, CAST(( PSL.dDeductible
                                                              / currency.DROE ) AS DECIMAL(18,
                                                              2))), '0') ,--from policylimit
                                            bExposureIncluded = bExposureIncluded ,
                                            bIsAggregateLimit = CASE
                                                              WHEN TOL.sTypeOfLimitBasis LIKE '%Aggregate%'
                                                              THEN 1
                                                              ELSE 0
                                                              END ,
                                            RowNum = ROW_NUMBER() OVER ( PARTITION BY lPolicySectionKey,
                                                              ( CASE
                                                              WHEN TOL.sTypeOfLimitBasis LIKE '%Aggregate%'
                                                              THEN 1
                                                              ELSE 0
                                                              END ) ORDER BY bExposureIncluded )
                                  FROM      SRC_LLOYDS_DB.dbo.PolicySectionLimit PSL
                                            LEFT JOIN EDW_Staging.openbox.OriginalCurrency currency ON PSL.lSLLimitCcyKey = currency.lcurrencykey
                                            LEFT JOIN SRC_LLOYDS_DB.dbo.TypeOfLimitBasis TOL ON PSL.lSLTypeOfLimitBasisKey = TOL.lTypeOfLimitBasisKey
                                  WHERE     TOL.sCode <> 'RPL'---exclude policy level
                                ) v
                       WHERE    RowNum = 1
                     )
            SELECT  *
            INTO    #LimitsSection
            FROM    CTE_LimitsSection;

/*****************************
Update AGG Limits
******************************/

        UPDATE  CS
        SET     SEC_AGG_LMT_DESC = NULL ,
                SEC_AGG_LMT_AMT = Limits.LimitAmountUSD ,
                SEC_AGG_LMT_PCT = NULL ,
                SEC_AGG_LMT_PCT_PREM = NULL ,
                SEC_AGG_LMT_AMT_CENT_PCT = Limits.ExcessAmountUSD ,
                SEC_AGG_LMT_AWAC_AMT = Limits.ExposureAmountUSD
--SEC_OCC_LMT_DESC						= NULL,
--SEC_OCC_LMT_AMT							= CASE bIsAggregateLimit WHEN 0 THEN Limits.LimitAmountUSD ELSE '0' END,
--SEC_OCC_LMT_PCT							= NULL,
--SEC_OCC_LMT_PCT_PREM					= NULL,
--SEC_OCC_LMT_AMT_CENT_PCT				= CASE bIsAggregateLimit WHEN 0 THEN Limits.ExcessAmountUSD ELSE '0' END,
--SEC_OCC_LMT_AWAC_AMT					= CASE bIsAggregateLimit WHEN 0 THEN Limits.ExposureAmountUSD ELSE '0' END
        FROM    EDW_Staging.openbox.ContractSection CS
                JOIN #LimitsSection Limits ON Limits.lPolicySectionKey = CS.lpolicysectionkey
        WHERE   bIsAggregateLimit = 1;


/*******************************
Update OCC limits
*******************************/

        UPDATE  CS
        SET     SEC_OCC_LMT_DESC = NULL ,
                SEC_OCC_LMT_AMT = Limits.LimitAmountUSD ,
                SEC_OCC_LMT_PCT = NULL ,
                SEC_OCC_LMT_PCT_PREM = NULL ,
                SEC_OCC_LMT_AMT_CENT_PCT = Limits.ExcessAmountUSD ,
                SEC_OCC_LMT_AWAC_AMT = Limits.ExposureAmountUSD
        FROM    EDW_Staging.openbox.ContractSection CS
                JOIN #LimitsSection Limits ON Limits.lPolicySectionKey = CS.lpolicysectionkey
        WHERE   bIsAggregateLimit = 0;

/*****************************
UPDATE CONTRACT_NBR for policies below. Append letter suffix to contract_nbr when NOT 'A'
*****************************/

        UPDATE  CS
        SET     CONTRACT_NBR = CASE WHEN LEFT(RIGHT(CNTRCT_SEC_REF, 2), 1) != 'A'
                                    THEN CONTRACT_NBR
                                         + LEFT(RIGHT(CNTRCT_SEC_REF, 2), 1)
                                    ELSE CONTRACT_NBR
                               END
        FROM    EDW_Staging.openbox.ContractSection CS
        WHERE   CNTRCT_SEC_REF IN ( 'P06672H15AA', 'P06672H15BA',
                                    'P06791E15AA', 'P06791E15BA',
                                    'P06791E15CA' )
                AND RIGHT(CS.CONTRACT_NBR, 1) = '5';
						
		/*Gather info for etl_controller*/
			
        SET @vn_rows_processed = ROWCOUNT_BIG();
        SET @vn_last_processed_event_id = SCOPE_IDENTITY();
        SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;
        SELECT  @vn_max_event_id = ISNULL(@vn_last_processed_event_id,
                                          @vn_max_event_id);
                                         
        SELECT  @vdt_data_datetime = ( SELECT   sql_date
                                       FROM     ETL.dbo.day
                                       WHERE    today = 1
                                     );    

		/*Update etl_controller:*/
                       
        EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
            @pn_rows_processed = @vn_rows_processed,
            @pdt_data_datetime = @vdt_data_datetime,
            @pdt_process_start_datetime = @vdt_process_start_datetime,
            @pdt_process_end_datetime = @vdt_process_end_datetime,
            @pn_error_number = @vn_error, @ps_comment = NULL,
            @pn_max_processed_event_id = @vn_max_event_id;						
						
        COMMIT TRANSACTION; 

    END TRY

    BEGIN CATCH
        
        IF @@TRANCOUNT > 0
            BEGIN
                ROLLBACK TRANSACTION;
            END;

        SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;

        SET @vs_user_message = 'Error: Loading table_name between '
            + CAST(@vn_last_processed_event_id + 1 AS VARCHAR) + ' and '
            + CAST(@vn_max_event_id AS VARCHAR) + '.';

		/*Update etl_controller:*/

        EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
            @pn_rows_processed = @vn_rows_processed,
            @pdt_process_start_datetime = @vdt_process_start_datetime,
            @pdt_data_datetime = @vdt_data_datetime,
            @pdt_process_end_datetime = @vdt_process_end_datetime,
            @pn_error_number = @vn_error, @ps_comment = @vs_user_message,
            @pn_max_processed_event_id = @vn_max_event_id;
            
		/*Log error in error_log table */

        EXEC ETL.dbo.insert_error_log @process_name = @vs_process_name,
            @object_name = @vs_object_name, @user_message = @vs_user_message,
            @status = 0, @remedy = 'Contact EDW team';

		/*Raise error to SQL Agent*/

        SET @vs_user_message = ERROR_MESSAGE();
        SET @vn_error_severity = ERROR_SEVERITY();
        SET @vn_error_state = ERROR_STATE();

        RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state );

    END CATCH;	


