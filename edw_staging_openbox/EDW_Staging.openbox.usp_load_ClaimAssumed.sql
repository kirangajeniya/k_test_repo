-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_ClaimAssumed


CREATE PROCEDURE openbox.usp_load_ClaimAssumed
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

        TRUNCATE TABLE EDW_Staging.openbox.ClaimAssumed;

        INSERT  INTO EDW_Staging.openbox.ClaimAssumed
                ( TIRS_CLM_CD ,
                  TIRS_CLM_NAME ,
                  TRTY ,
                  TIRS_CLM_TYP_CD ,
                  CLMT ,
                  EXMNR_CD ,
                  CEDNG_REF_NBR ,
                  TIRS_LOB_CD ,
                  BRKR_REF_NBR ,
                  CLM_PLCY_TYP_CD ,
                  CLM_NTR_CD ,
                  INJR_TYP_CD ,
                  ALAE_CD ,
                  PLCY_LMT ,
                  LOC ,
                  CITY ,
                  ZIP ,
                  LIAB_ASSMNT_CD ,
                  FNL_DSP_CD ,
                  GRSS_STLMT_AMT ,
                  CDNT_SHR_STLMT ,
                  PLNTF_AGE ,
                  TRIAL_YR ,
                  PTNL_REC_AMT ,
                  OLD_CLM_NBR ,
                  RPRT_OFF_CD ,
                  LAST_MOD_CD ,
                  DSP_TOT_AMT ,
                  DSP_RES_AMT ,
                  RES_TYP_CD ,
                  RES_STATUS_CD ,
                  RES_RSN_CD ,
                  CLM_RES_CD ,
                  LOSS_DESC ,
                  REINSTMT_AMT ,
                  PARENT_CLM_NBR ,
                  CNTY_CD ,
                  TIRS_CLM_STATUS_CD ,
                  CRSS_REF_CLM_NBR ,
                  CLM_CAT_CD ,
                  INSRD ,
                  CLM_CREATE_DT ,
                  CLM_CREATE_ID ,
                  PAYEE

                )
                SELECT  'LCL' + CONVERT(VARCHAR(200), CLS.lClaimSectionKey) AS TIRS_CLM_CD ,
                        CONVERT(VARCHAR(200), COALESCE(NULLIF(CL.sMarketReference,
                                                              ''), 'Uncoded')) AS TIRS_CLM_NAME ,
                        CONVERT(VARCHAR(200), COALESCE(NULLIF(CC.TRTY_NO, ''),
                                                       '-9999')) AS TRTY ,
                        '-9999' AS TIRS_CLM_TYP_CD ,
                        CONVERT(VARCHAR(200), COALESCE(NULLIF(CL.sClaimant, ''),
                                                       'Uncoded')) AS CLMT ,
                        '-9999' AS EXMNR_CD ,
                        '-9999' AS CEDNG_REF_NBR ,
                        '-9999' AS TIRS_LOB_CD ,
                        CONVERT(VARCHAR(200), COALESCE(NULLIF(CL.sBrokerReference1,
                                                              ''), '-9999')) AS BRKR_REF_NBR ,
                        '-9999' AS CLM_PLCY_TYP_CD ,
                        CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), CL.lTypeOfLossKey),
                                             '')) = 0 THEN '-9999'
                             ELSE 'LR'
                                  + CONVERT(VARCHAR(200), CL.lTypeOfLossKey)
                        END AS CLM_NTR_CD ,
                        '-9999' AS INJR_TYP_CD ,
                        '-9999' AS ALAE_CD ,
                        '0' AS PLCY_LMT ,
                        CONVERT(VARCHAR(200), COALESCE(NULLIF(CL.sLocationDescription,
                                                              ''), 'Uncoded')) AS LOC ,
                        'Uncoded' AS CITY ,
                        'Uncoded' AS ZIP ,
                        '-9999' AS LIAB_ASSMNT_CD ,
                        '-9999' AS FNL_DSP_CD ,
                        '0' AS GRSS_STLMT_AMT ,
                        '0' AS CDNT_SHR_STLMT ,
                        'Uncoded' AS PLNTF_AGE ,
                        COALESCE(NULLIF(CONVERT(VARCHAR(200), CL.nYearOfAccount),
                                        ''), 'Uncoded') AS TRIAL_YR ,
                        '0' AS CDNT_SHR_STLMT ,
                        '0' AS OLD_CLM_NBR ,
                        CONVERT(VARCHAR(20), COALESCE(NULLIF(CC.RPT_OFF_CD, ''),
                                                      '-9999')) AS RPRT_OFF_CD ,
                        '-9999' AS LAST_MOD_CD ,
                        '0' AS DSP_TOT_AMT ,
                        '0' AS DSP_RES_AMT ,
                        '-9999' AS RES_TYP_CD ,
                        '-9999' AS RES_STATUS_CD ,
                        '-9999' AS RES_RSN_CD ,
                        '-9999' AS CLM_RES_CD ,
                        CONVERT(VARCHAR(2000), COALESCE(NULLIF(CL.sClaimDescription,
                                                              ''), 'Uncoded')) AS LOSS_DESC ,
                        '0' AS REINSTMT_AMT ,
                        CONVERT(VARCHAR(200), COALESCE(NULLIF(CL.sOrigClaimReference,
                                                              ''), '-9999')) AS PARENT_CLM_NBR ,
                        '-9999' AS CNTY_CD ,
                        '-9999' AS TIRS_CLM_STATUS_CD ,
                        CONVERT(VARCHAR(200), COALESCE(NULLIF(CL.sClaimReference,
                                                              ''), '-9999')) AS CRSS_REF_CLM_NBR ,
                        CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(20), CL.lCatCodeKey),
                                             '')) = 0 THEN '-9999'
                             --ELSE 'LR' + CONVERT(VARCHAR(20), CL.lCatCodeKey)
							 ELSE CONVERT(VARCHAR(20), CL.lCatCodeKey)  -- don't use 'LR' prefix - our join to EDW_PREPROD.cognos.att_clm_cat will fail
							                                            -- there is no openbox specific assumed cat codes - OB uses TIRS cat codes.
																		-- This field is only used in MAP_TIRS_CLM, it is not used in att_tirs_clm (the assumed claim dim)
                        END AS CLM_CAT_CD ,
                        CONVERT(VARCHAR(200), COALESCE(NULLIF(CC.CDNG_COMPANY_REF,
                                                              ''), 'Uncoded')) AS INSRD ,
                        CONVERT(VARCHAR(20), COALESCE(CONVERT(VARCHAR, CL.dtClaim1stReported, 120),
                                                      '1900-01-01')) AS CLM_CREATE_DT ,
                        '-9999' AS CLM_CREATE_ID ,
                        CASE WHEN LEN(ISNULL(CONVERT(VARCHAR(200), CM.lPayeeContactKey),
                                             '')) = 0 THEN 'Uncoded'
                             ELSE CONVERT(VARCHAR(200), CM.lPayeeContactKey)
                        END AS PAYEE
                FROM    SRC_LLOYDS_DB.dbo.Claim CL
                        INNER JOIN SRC_LLOYDS_DB.dbo.ClaimSection CLS ON CL.lClaimKey = CLS.lClaimKey
--***************************************
-- using LEFT instead of INNER only to test reports
--left JOIN EDW_Staging.dbo.TIRS_STG_CBE_Contract_LLYDS CC -- pick up only assumed records and all policies are active
                        JOIN EDW_Staging.openbox.Contract CC -- pick up only assumed records and all policies are active
                        ON CL.lPolicyKey = CC.lPolicyKey
--***************************************
                        LEFT OUTER  JOIN ( SELECT   rn = ROW_NUMBER() OVER ( PARTITION BY lClaimSectionKey ORDER BY lClaimMovementKey DESC ) ,
                                                    lClaimSectionKey ,
                                                    lPayeeContactKey
                                           FROM     SRC_LLOYDS_DB.dbo.ClaimMovement
                                         ) CM ON CM.lClaimSectionKey = CLS.lClaimSectionKey
                                                 AND CM.rn = 1;
 
 /*
 --we no longer want to load EDW_Staging.dbo.TIRS_STG_CLM_CBE_Claim - if we do kalido will pick it up and try to populate the TDS
 --RMG 2022

        DELETE  FROM EDW_Staging.dbo.TIRS_STG_CLM_CBE_Claim
        WHERE   TIRS_CLM_CD LIKE 'LCL%';
  
        INSERT  INTO EDW_Staging.dbo.TIRS_STG_CLM_CBE_Claim
                ( TIRS_CLM_CD ,
                  TIRS_CLM_NAME ,
                  TRTY ,
                  TIRS_CLM_TYP_CD ,
                  CLMT ,
                  EXMNR_CD ,
                  CEDNG_REF_NBR ,
                  TIRS_LOB_CD ,
                  BRKR_REF_NBR ,
                  CLM_PLCY_TYP_CD ,
                  CLM_NTR_CD ,
                  INJR_TYP_CD ,
                  ALAE_CD ,
                  PLCY_LMT ,
                  LOC ,
                  CITY ,
                  ZIP ,
                  LIAB_ASSMNT_CD ,
                  FNL_DSP_CD ,
                  GRSS_STLMT_AMT ,
                  CDNT_SHR_STLMT ,
                  PLNTF_AGE ,
                  TRIAL_YR ,
                  PTNL_REC_AMT ,
                  OLD_CLM_NBR ,
                  RPRT_OFF_CD ,
                  LAST_MOD_CD ,
                  DSP_TOT_AMT ,
                  DSP_RES_AMT ,
                  RES_TYP_CD ,
                  RES_STATUS_CD ,
                  RES_RSN_CD ,
                  CLM_RES_CD ,
                  LOSS_DESC ,
                  REINSTMT_AMT ,
                  PARENT_CLM_NBR ,
                  CNTY_CD ,
                  TIRS_CLM_STATUS_CD ,
                  CRSS_REF_CLM_NBR ,
                  CLM_CAT_CD ,
                  INSRD ,
                  CLM_CREATE_DT ,
                  CLM_CREATE_ID ,
                  PAYEE
                )
                SELECT  TIRS_CLM_CD ,
                        TIRS_CLM_NAME ,
                        TRTY ,
                        TIRS_CLM_TYP_CD ,
                        CLMT ,
                        EXMNR_CD ,
                        CEDNG_REF_NBR ,
                        TIRS_LOB_CD ,
                        BRKR_REF_NBR ,
                        CLM_PLCY_TYP_CD ,
                        CLM_NTR_CD ,
                        INJR_TYP_CD ,
                        ALAE_CD ,
                        PLCY_LMT ,
                        LOC ,
                        CITY ,
                        ZIP ,
                        LIAB_ASSMNT_CD ,
                        FNL_DSP_CD ,
                        GRSS_STLMT_AMT ,
                        CDNT_SHR_STLMT ,
                        PLNTF_AGE ,
                        TRIAL_YR ,
                        PTNL_REC_AMT ,
                        OLD_CLM_NBR ,
                        RPRT_OFF_CD ,
                        LAST_MOD_CD ,
                        DSP_TOT_AMT ,
                        DSP_RES_AMT ,
                        RES_TYP_CD ,
                        RES_STATUS_CD ,
                        RES_RSN_CD ,
                        CLM_RES_CD ,
                        LOSS_DESC ,
                        REINSTMT_AMT ,
                        PARENT_CLM_NBR ,
                        CNTY_CD ,
                        TIRS_CLM_STATUS_CD ,
                        CRSS_REF_CLM_NBR ,
                        CLM_CAT_CD ,
                        INSRD ,
                        CLM_CREATE_DT ,
                        CLM_CREATE_ID ,
                        PAYEE
                FROM    EDW_Staging.dbo.ClaimAssumed;
 */
						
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


